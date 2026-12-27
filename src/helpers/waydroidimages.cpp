#include "waydroid.h"
#include <QDir>
#include <QFile>
#include <QLockFile>
#include <QProcess>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSettings>
#include <QStorageInfo>
#include <QTemporaryDir>
#include <cstdio>

namespace Waydroid
{
namespace
{
QString savePreference(const QString &path, const QString &variant)
{
    if (!QDir().mkpath(QFileInfo(path).path()))
        return QStringLiteral("Cannot create preference directory");
    QSaveFile out(path);
    const QByteArray bytes = "[waydroid]\nimage=" + variant.toUtf8() + '\n';
    if (!out.open(QIODevice::WriteOnly) || out.write(bytes) != bytes.size()
        || !out.setPermissions(QFile::ReadOwner | QFile::WriteOwner | QFile::ReadGroup | QFile::ReadOther)
        || !out.commit())
        return out.errorString();
    return {};
}

QString execute(const QString &program, const QStringList &args, const Progress &progress, const Cancelled &cancelled)
{
    QProcess process;
    auto env = QProcessEnvironment::systemEnvironment();
    env.insert("PATH", "/usr/sbin:/usr/bin:/sbin:/bin");
    // Waydroid buffers download progress when its output is piped.
    env.insert("PYTHONUNBUFFERED", "1");
    process.setProcessEnvironment(env);
    process.setProcessChannelMode(QProcess::MergedChannels);
    process.setStandardInputFile(QProcess::nullDevice());
    process.start(program, args);
    if (!process.waitForStarted())
        return program + ": " + process.errorString();

    static const QRegularExpression transfer(R"(\[Downloading\]\s*[\d.]+ MB/[\d.]+ MB\s*[\d.]+\s*[kKMGT]?B/s)");
    QString tail, failure;
    while (process.state() != QProcess::NotRunning) {
        if (cancelled()) {
            process.kill();
            process.waitForFinished(-1);
            return QStringLiteral("cancelled");
        }
        process.waitForReadyRead(200);
        const QString chunk = QString::fromUtf8(process.readAll());
        if (chunk.isEmpty())
            continue;
        tail = QString(tail + chunk).right(8192);
        auto matches = transfer.globalMatch(tail);
        while (matches.hasNext()) {
            const auto match = matches.next();
            if (match.capturedEnd() > tail.size() - chunk.size())
                progress(match.captured());
        }
        if (tail.contains("ERROR:"))
            failure = tail.section("ERROR:", -1).trimmed();
    }
    tail += QString::fromUtf8(process.readAll());
    if (tail.contains("ERROR:"))
        failure = tail.section("ERROR:", -1).trimmed();
    if (!failure.isEmpty())
        return failure;
    if (process.exitStatus() != QProcess::NormalExit || process.exitCode())
        return tail.trimmed().isEmpty() ? QStringLiteral("waydroid exited with code %1").arg(process.exitCode()) : tail.trimmed();
    return {};
}

QString verify(const Paths &paths, const QString &variant, const QStringList &files)
{
    for (const auto &path : files) {
        if (QFileInfo(path).size() <= 0)
            return QStringLiteral("Missing or empty file: %1").arg(path);
    }
    QSettings cfg(files.first(), QSettings::IniFormat);
    cfg.sync();
    if (!QFileInfo(paths.work + "/rootfs").isDir()
        || QFileInfo(cfg.value("waydroid/system_ota").toString()).baseName() != variant
        || cfg.value("waydroid/system_datetime").toLongLong() <= 0
        || cfg.value("waydroid/vendor_datetime").toLongLong() <= 0)
        return QStringLiteral("Incomplete Waydroid installation");
    return {};
}

// Edit only the timestamps. Rewriting the whole file via QSettings would
// change the syntax of unrelated Android properties in Waydroid's INI file.
QString resetDates(const QString &path)
{
    QFile input(path);
    if (!input.open(QIODevice::ReadOnly))
        return input.errorString();
    QString text = QString::fromUtf8(input.readAll());
    if (input.error() != QFileDevice::NoError)
        return input.errorString();
    text.replace(QRegularExpression(R"((?m)^((?:system|vendor)_datetime\s*=\s*)\d+)"), "\\1" "0");
    QSaveFile output(path);
    const auto bytes = text.toUtf8();
    if (!output.open(QIODevice::WriteOnly) || output.write(bytes) != bytes.size() || !output.commit())
        return output.errorString();
    return {};
}
}

QString manage(const QString &action, const QString &variant, const Progress &progress,
               const Cancelled &cancelled, const Paths &paths)
{
    if (!variants.contains(variant) || !imageActions.contains(action))
        return QStringLiteral("Invalid image operation");
    if (!QDir().mkpath(paths.work))
        return QStringLiteral("Cannot create Waydroid directory");
    QLockFile lock(paths.work + "/.maui-images.lock");
    lock.setStaleLockTime(0);
    if (!lock.tryLock())
        return QStringLiteral("Cannot lock Waydroid image directory");
    if (action == "prefer")
        return savePreference(paths.preference, variant);

    const QString config = paths.work + "/waydroid.cfg";
    const QString images = paths.work + "/images";
    const QStringList files{config, images + "/system.img", images + "/vendor.img"};
    if (QFileInfo(images).isSymLink())
        return QStringLiteral("External images");
    QStringList existing;
    for (const auto &path : files) {
        const QFileInfo file(path);
        if (file.isSymLink() || (file.exists() && !file.isFile()))
            return QStringLiteral("Invalid image file: %1").arg(path);
        if (file.exists())
            existing.append(path);
    }
    const bool initialized = existing.contains(config);
    if (!initialized && ((action != "install" && action != "repair") || !existing.isEmpty()))
        return QStringLiteral("No managed Waydroid configuration");
    if (action == "install" && QFileInfo(paths.work + "/rootfs").isDir()
        && std::all_of(files.cbegin(), files.cend(), [](const auto &f) { return QFileInfo(f).size() > 0; }))
        return QStringLiteral("Already installed");
    for (const QString &mount : QStringList{"rootfs", "rootfs/system"}) {
        const QString path = paths.work + "/" + mount;
        if (QFileInfo::exists(path) && QStorageInfo(path).rootPath() == path)
            return QStringLiteral("Active Waydroid mount");
    }
    if (QFileInfo::exists(paths.work + "/lxc/waydroid/config")) {
        QProcess lxc;
        lxc.start("/usr/bin/lxc-info", {"-P", paths.work + "/lxc", "-n", "waydroid", "-sH"});
        if (!lxc.waitForFinished() || lxc.exitCode() || lxc.readAllStandardOutput().trimmed() != "STOPPED")
            return QStringLiteral("Cannot confirm that the Waydroid container is stopped");
    }

    QStringList args{"init", "-f", "-s", variant};
    if (initialized) {
        const QSettings cfg(config, QSettings::IniFormat);
        const QString system = cfg.value("waydroid/system_ota").toString();
        const QString vendor = cfg.value("waydroid/vendor_ota").toString();
        if (cfg.value("waydroid/images_path", images).toString() != images
            || !system.section('/', 0, -4).startsWith("https://") || !vendor.section('/', 0, -3).startsWith("https://")
            || !variants.contains(QFileInfo(system).baseName()))
            return QStringLiteral("External images or unsupported channels");
        args.append(QStringList{"-c", system.section('/', 0, -4), "-r", system.section('/', -3, -3),
                                "-v", vendor.section('/', 0, -3)});
    }
    if (!initialized && action == "repair")
        args = QStringList{"init", "-s", variant};
    if (action == "upgrade")
        args = QStringList{"upgrade"};

    // Waydroid changes the configuration before extracting the images in place.
    QTemporaryDir backup(paths.work + "/.maui-backup-XXXXXX");
    if (!backup.isValid())
        return backup.errorString();
    QString error;
    QStringList saved;
    for (const auto &path : existing) {
        const QString copy = backup.filePath(QFileInfo(path).fileName());
        if (action == "remove") {
            if (std::rename(QFile::encodeName(path).constData(), QFile::encodeName(copy).constData())) {
                error = QStringLiteral("Cannot remove %1").arg(path);
                break;
            }
        } else {
            if (cancelled())
                return QStringLiteral("cancelled");
            if (QProcess::execute("/usr/bin/cp", {"--reflink=auto", "-p", path, copy}) != 0)
                return QStringLiteral("Cannot back up %1").arg(path);
        }
        saved.append(path);
    }
    if (action == "remove" && error.isEmpty())
        return {};
    if (initialized && (action == "repair" || action == "install"))
        error = resetDates(config);
    if (error.isEmpty())
        error = cancelled() ? QStringLiteral("cancelled") : execute(paths.executable, args, progress, cancelled);
    if (error.isEmpty())
        error = verify(paths, variant, files);
    if (error.isEmpty() && (action == "change" || !initialized))
        error = savePreference(paths.preference, variant);
    if (error.isEmpty())
        return {};

    for (const auto &path : files) {
        if (saved.contains(path)) {
            const auto copy = backup.filePath(QFileInfo(path).fileName());
            if (std::rename(QFile::encodeName(copy).constData(), QFile::encodeName(path).constData())) {
                backup.setAutoRemove(false);
                error += QStringLiteral("\nRestore failed: %1").arg(copy);
            }
        } else if (!existing.contains(path) && QFileInfo::exists(path) && !QFile::remove(path)) {
            error += QStringLiteral("\nCannot remove incomplete file: %1").arg(path);
        }
    }
    return error;
}
}
