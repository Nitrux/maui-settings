#include "waydroid.h"
#include <QCryptographicHash>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusReply>
#include <QDir>
#include <QElapsedTimer>
#include <QEventLoop>
#include <QScopeGuard>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QProcess>
#include <QRegularExpression>
#include <QSettings>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QSysInfo>
#include <QTemporaryDir>
#include <QTemporaryFile>
#include <QThread>
#include <QTimer>
#include <algorithm>

Q_LOGGING_CATEGORY(waydroidLog, "maui.settings.waydroid", QtWarningMsg)

namespace Waydroid
{
static const QStringList flags = {"multi_windows", "suspend", "reverse_scrolling"};
static const QStringList display = {"width", "height", "width_padding", "height_padding"};
static const QStringList compatibility = {"fake_touch", "fake_wifi"};

static QString contents(const QString &path)
{
    QFile file(path);
    return file.open(QIODevice::ReadOnly) ? QString::fromUtf8(file.readAll()) : QString();
}

bool restrictedHost(const QString &boot, const QString &cpu, const QString &product)
{
    const QRegularExpression vm("VirtualBox|VMware|KVM|Bochs|QEMU|Standard PC|Virtual Machine", QRegularExpression::CaseInsensitiveOption);
    return boot.simplified().split(' ').contains("boot=casper") || cpu.contains("hypervisor") || product.contains(vm);
}

bool restricted()
{
    for (const auto &dir : {"/cdrom/casper", "/run/live/medium/casper", "/run/initramfs/live/casper"}) {
        if (!QDir(dir).entryList({"*.squashfs", "*.dwarfs"}, QDir::Files).isEmpty())
            return true;
    }
    return restrictedHost(contents("/proc/cmdline"), contents("/proc/cpuinfo"), contents("/sys/class/dmi/id/product_name"));
}

qint64 latestBuild(const QByteArray &metadata, QString &error)
{
    QJsonParseError parse;
    const auto json = QJsonDocument::fromJson(metadata, &parse);
    if (parse.error) {
        error = parse.errorString();
        return 0;
    }
    qint64 latest = 0;
    const auto entries = json.object().value("response").toArray();
    for (const auto &entry : entries)
        latest = qMax(latest, entry.toObject().value("datetime").toInteger());
    return latest;
}

QString sessionStatus(const QMap<QString, QString> &session)
{
    if (session.isEmpty())
        return "stopped";
    const auto state = session.value("state");
    if (state == "STOPPED")
        return "stopped";
    if (state == "FREEZING")
        return "freezing";
    if (state == "FROZEN")
        return "frozen";
    return state == "RUNNING" ? "running" : "unknown";
}

static QString containerStatus()
{
    using Session = QMap<QString, QString>;
    static const auto type = qDBusRegisterMetaType<Session>();
    Q_UNUSED(type)
    auto message = QDBusMessage::createMethodCall("id.waydro.Container", "/ContainerManager",
                                                "id.waydro.ContainerManager", "GetSession");
    message.setAutoStartService(false);
    // This runs on a worker thread. An unreachable service cannot confirm a stop.
    QElapsedTimer timer;
    timer.start();
    qCInfo(waydroidLog) << "GetSession start, timeout 1500 ms";
    const auto bus = QDBusConnection::systemBus();
    const auto response = bus.call(message, QDBus::Block, 1500);
    const QDBusReply<Session> reply = response;
    if (!reply.isValid()) {
        qCInfo(waydroidLog) << "GetSession failed after" << timer.elapsed() << "ms, connected" << bus.isConnected()
                            << "signature" << response.signature() << reply.error().name() << reply.error().message();
    } else {
        qCInfo(waydroidLog) << "GetSession completed in" << timer.elapsed() << "ms, empty" << reply.value().isEmpty()
                            << "container state" << reply.value().value("state") << "mapped to" << sessionStatus(reply.value());
    }
    return reply.isValid() ? sessionStatus(reply.value()) : QStringLiteral("unknown");
}

bool validProperty(const QString &key, const QString &value)
{
    if (flags.contains(key))
        return value == "true" || value == "false";
    if (display.contains(key))
        return value.contains(QRegularExpression("^[0-9]{0,4}\\z"));
    return compatibility.contains(key) && value.contains(QRegularExpression("^[a-zA-Z0-9_.*,]{0,91}\\z"));
}

QVariantList applications(const QString &output, const QString &dataDir)
{
    QVariantList apps;
    QString name;
    const auto lines = output.split('\n');
    static const QRegularExpression packageName("^[A-Za-z0-9_.]+$");
    for (const auto &raw : lines) {
        const auto line = raw.trimmed();
        if (line.startsWith("Name: "))
            name = line.mid(6);
        if (!line.startsWith("packageName: "))
            continue;
        const auto package = line.mid(13).trimmed();
        if (!package.contains(packageName))
            continue;
        const QString icon = dataDir + "/icons/" + package + ".png";
        apps.append(QVariantMap{{"name", name.isEmpty() ? package : name}, {"package", package},
                                {"icon", QFileInfo(icon).isFile() ? QUrl::fromLocalFile(icon).toString() : QString()}});
        name.clear();
    }
    std::sort(apps.begin(), apps.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value("name").toString().compare(b.toMap().value("name").toString(), Qt::CaseInsensitive) < 0;
    });
    return apps;
}

namespace
{
struct Worker {
    const Paths &paths;
    QString dataDir;
    explicit Worker(const Paths &locations) : paths(locations), dataDir(paths.data)
    {
        if (dataDir.isEmpty())
            dataDir = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + "/waydroid/data";
    }
    QString error;
    QVariantMap state;
    QString base;
    QString vendorUrl;

    QString status() const
    {
        return paths.session ? paths.session() : containerStatus();
    }

    QString run(const QStringList &args)
    {
        if (!error.isEmpty())
            return {};
        // Property values and app-list output can contain private package IDs.
        const auto command = args.mid(0, args.first() == "prop" ? 3 : 2).join(' ');
        QElapsedTimer timer;
        timer.start();
        qCInfo(waydroidLog) << "CLI start" << command;
        QProcess process;
        process.start(paths.executable, args);
        if (!process.waitForStarted() || !process.waitForFinished(15000)) {
            qCInfo(waydroidLog) << "CLI failed" << command << timer.elapsed() << "ms" << process.errorString();
            error = paths.executable + " " + args.join(' ') + ": " + process.errorString();
            process.kill();
            process.waitForFinished();
            return {};
        }
        const QString output = QString::fromUtf8(process.readAllStandardOutput()).trimmed();
        const QString detail = QString::fromUtf8(process.readAllStandardError()).trimmed();
        static const QRegularExpression failed("ERROR:|Failed to|session is stopped", QRegularExpression::CaseInsensitiveOption);
        if (process.exitCode() || process.exitStatus() != QProcess::NormalExit || detail.contains(failed)) {
            error = detail.isEmpty() ? output : detail;
            if (error.isEmpty())
                error = QStringLiteral("waydroid exited with code %1").arg(process.exitCode());
        }
        qCInfo(waydroidLog) << "CLI finished" << command << timer.elapsed() << "ms, exit" << process.exitCode()
                            << "status" << process.exitStatus() << "failed" << !error.isEmpty()
                            << "stderr present" << !detail.isEmpty() << "empty output" << output.isEmpty();
        return output;
    }

    void session(const QString &action)
    {
        if (action != "start") {
            run({"session", "stop"});
            for (int i = 0; ; ++i) {
                if (!error.isEmpty() || status() == "stopped")
                    break;
                if (i == 19) {
                    error = "Waydroid did not stop";
                    return;
                }
                QThread::msleep(500);
            }
        }
        if (action == "stop" || !error.isEmpty())
            return;

        QProcess process;
        process.setProgram(paths.executable);
        process.setArguments({"session", "start"});
        process.setStandardInputFile(QProcess::nullDevice());
        process.setStandardOutputFile(QProcess::nullDevice());
        process.setStandardErrorFile(QProcess::nullDevice());
        if (!process.startDetached()) {
            error = process.errorString();
            return;
        }
        QDeadlineTimer deadline(60000);
        while (!deadline.hasExpired()) {
            error.clear();
            const auto current = status();
            if ((current == "running" || current == "frozen") && run({"prop", "get", "sys.boot_completed"}) == "1" && error.isEmpty())
                return;
            QThread::sleep(1);
        }
        if (error.isEmpty())
            error = "Android did not finish starting";
    }

    void environment(bool localOnly = false)
    {
        const QString config = paths.work + "/waydroid.cfg";
        QSettings cfg(config, QSettings::IniFormat);
        cfg.beginGroup("waydroid");
        const QString images = cfg.value("images_path", QString(paths.work + "/images")).toString();
        const QFileInfo system(images + "/system.img"), vendor(images + "/vendor.img");
        const bool installed = !cfg.childKeys().isEmpty() && QFileInfo(paths.work + "/rootfs").isDir()
            && system.isFile() && vendor.isFile() && system.size() > 0 && vendor.size() > 0;
        const QString ota = cfg.value("system_ota").toString();
        vendorUrl = cfg.value("vendor_ota").toString();
        const QString variant = QFileInfo(ota).baseName();
        QString arch = cfg.value("arch", QSysInfo::currentCpuArchitecture()).toString();
        if (arch == "aarch64")
            arch = "arm64";
        const QSettings preference(paths.preference, QSettings::IniFormat);
        const QSettings channels(paths.channels, QSettings::IniFormat);
        QString preferred = preference.value("waydroid/image").toString();
        if (!variants.contains(preferred))
            preferred = channels.value("channels/system_type").toString();
        base = channels.value("channels/system_channel", "https://ota.waydro.id/system").toString()
            + "/" + channels.value("channels/rom_type", "lineage").toString() + "/waydroid_" + arch;
        if (ota.startsWith("https://"))
            base = ota.section('/', 0, -2);
        const QFileInfo data(dataDir);
        const QString identity = base + "|" + ota + "|" + vendorUrl;
        qCInfo(waydroidLog) << "configuration readable" << QFileInfo(config).isReadable() << "INI status" << cfg.status()
                            << "rootfs" << QFileInfo(paths.work + "/rootfs").isDir() << "system bytes" << system.size()
                            << "vendor bytes" << vendor.size() << "installed" << installed << "local only" << localOnly;
        state = {
            {"status", !installed ? QStringLiteral("uninitialized") : localOnly ? QStringLiteral("unknown") : status()},
            {"installed", installed}, {"arch", arch}, {"image", variants.contains(variant) ? variant : QString()},
            {"variants", variants},
            {"preferred", variants.contains(preferred) ? preferred : QStringLiteral("VANILLA")},
            {"channelId", QString::fromLatin1(QCryptographicHash::hash(identity.toUtf8(), QCryptographicHash::Sha256).toHex())},
            {"build", cfg.value("system_datetime").toLongLong()}, {"vendorBuild", cfg.value("vendor_datetime").toLongLong()},
            {"imageBytes", system.size() + vendor.size()}, {"hasData", data.isDir() && !data.isSymLink()},
            {"managed", !QFileInfo::exists(config) || (images == paths.work + "/images" && variants.contains(variant)
                        && ota.startsWith("https://") && vendorUrl.startsWith("https://"))}
        };
    }

    void check()
    {
        QNetworkAccessManager network;
        QEventLoop loop;
        QMap<QString, QNetworkReply *> replies;
        QStringList keys = variants;
        if (state.value("installed").toBool())
            keys.append("vendor");
        for (const auto &key : keys) {
            const QUrl url(key == "vendor" ? vendorUrl : QString(base + "/" + key + ".json"));
            if (url.scheme() != "https") {
                error = "An HTTPS image channel is required";
                return;
            }
            auto *reply = network.get(QNetworkRequest(url));
            replies.insert(key, reply);
            QObject::connect(reply, &QNetworkReply::finished, &loop, [&] {
                if (std::all_of(replies.cbegin(), replies.cend(), [](auto *r) { return r->isFinished(); }))
                    loop.quit();
            });
        }
        QTimer::singleShot(12000, &loop, &QEventLoop::quit);
        loop.exec();
        QVariantMap builds;
        QStringList available;
        QString failure;
        for (const auto &key : keys) {
            auto *reply = replies.value(key);
            if (!reply->isFinished())
                reply->abort();
            QString detail;
            if (reply->error())
                detail = reply->errorString();
            const qint64 latest = detail.isEmpty() ? latestBuild(reply->read(1048576), detail) : 0;
            qCInfo(waydroidLog) << "channel" << key << "network result" << reply->error()
                                << "HTTP" << reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt()
                                << "latest" << latest << "failed" << !detail.isEmpty();
            if (!detail.isEmpty()) {
                if (key == "vendor" || key == state.value("image").toString()) {
                    error = detail;
                    return;
                }
                if (failure.isEmpty())
                    failure = detail;
                continue;
            }
            if (latest > 0) {
                builds.insert(key, latest);
                if (key != "vendor")
                    available.append(key);
            }
        }
        if (available.isEmpty()) {
            error = failure.isEmpty() ? QStringLiteral("No Android images available from this channel") : failure;
            return;
        }
        if (state.value("installed").toBool()) {
            const auto system = builds.value(state.value("image").toString()).toLongLong();
            const auto vendor = builds.take("vendor").toLongLong();
            if (!system || !vendor) {
                error = "Could not check both Android image channels";
                return;
            }
            state.insert("vendorUpdate", vendor);
            state.insert("update", system > state.value("build").toLongLong() || vendor > state.value("vendorBuild").toLongLong());
        }
        state.insert("available", available);
        state.insert("builds", builds);
    }

    void storage()
    {
        const bool exists = state.value("hasData").toBool();
        state.insert("freeBytes", QStorageInfo(exists ? dataDir : QDir::homePath()).bytesAvailable());
        state.insert("dataBytes", 0);
        if (exists) {
            QElapsedTimer timer;
            timer.start();
            qCInfo(waydroidLog) << "storage scan started";
            QProcess du;
            du.start("/usr/bin/du", {"-sx", "-B1", "--", dataDir});
            const bool done = du.waitForFinished(30000);
            if (!done) {
                du.kill();
                du.waitForFinished();
            }
            qCInfo(waydroidLog) << "storage scan finished" << timer.elapsed() << "ms, completed" << done << "exit" << du.exitCode();
            state.insert("partial", !done || du.exitCode() != 0);
            state.insert("dataBytes", du.readAllStandardOutput().simplified().split(' ').value(0).toLongLong());
        }
    }

    void details()
    {
        if (state.value("status") != "running" && state.value("status") != "frozen")
            return;
        state.insert("version", run({"prop", "get", "ro.build.version.release"}));
        const auto keys = flags + display + compatibility;
        for (const auto &key : keys)
            state.insert(key, run({"prop", "get", "persist.waydroid." + key}));
        state.insert("apps", applications(run({"app", "list"}), dataDir));
    }

    void exportReport()
    {
        QString folder = paths.downloads.isEmpty() ? QStandardPaths::writableLocation(QStandardPaths::DownloadLocation) : paths.downloads;
        if (!QFileInfo(folder).isDir())
            folder = QDir::homePath();
        QTemporaryFile file(folder + "/waydroid-XXXXXX.json");
        auto report = state;
        report.insert("kernel", QSysInfo::kernelVersion());
        const auto bytes = QJsonDocument::fromVariant(report).toJson();
        if (!file.open() || file.write(bytes) != bytes.size() || !file.flush()) {
            error = file.errorString();
            return;
        }
        file.setAutoRemove(false);
        state.insert("file", file.fileName());
    }

    void factoryReset()
    {
        if (state.value("status") != "stopped" || !state.value("hasData").toBool() || QStorageInfo(dataDir).rootPath() == dataDir) {
            error = "Cannot reset Android data";
            return;
        }
        QTemporaryDir backup(QFileInfo(dataDir).path() + "/backup-XXXXXX");
        if (!backup.isValid() || !QDir().rename(dataDir, backup.filePath("data"))) {
            error = backup.isValid() ? QStringLiteral("Cannot move Android data to backup") : backup.errorString();
            return;
        }
        backup.setAutoRemove(false);
        state.insert("file", backup.path());
        state.insert("hasData", false);
    }

    void apply(const QString &action, const QStringList &args)
    {
        if (action == "start" || action == "stop" || action == "restart") {
            session(action);
            if (error.isEmpty())
                environment();
            return;
        }
        if (state.value("status") != "running" && state.value("status") != "frozen") {
            error = "Start Waydroid before changing settings";
            return;
        }
        if (action == "settings") {
            run({"app", "launch", "com.android.settings"});
            return;
        }
        if (action == "storage") {
            run({"app", "intent", "android.settings.INTERNAL_STORAGE_SETTINGS", ""});
            return;
        }
        QStringList keys;
        if (action == "reset")
            keys = flags + display + compatibility;
        else if (action == "display" && args.size() == display.size())
            keys = display;
        else if (action == "set" && !args.isEmpty() && args.size() % 2 == 0) {
            for (qsizetype i = 0; i < args.size(); i += 2)
                keys.append(args.at(i));
        }
        else {
            error = "Invalid Waydroid operation";
            return;
        }
        for (qsizetype i = 0; i < keys.size(); ++i) {
            if (action != "reset" && !validProperty(keys.at(i), args.value(action == "set" ? 2 * i + 1 : i))) {
                error = "Invalid Android property";
                return;
            }
        }
        for (qsizetype i = 0; i < keys.size(); ++i)
            run({"prop", "set", "persist.waydroid." + keys.at(i), action == "reset" ? QString() : args.at(action == "set" ? 2 * i + 1 : i)});
    }
};
}

QVariantMap query(const QString &action, const QStringList &args, const Paths &paths)
{
    QElapsedTimer timer;
    timer.start();
    qCInfo(waydroidLog) << "query start" << action;
    if (paths.executable == "/usr/bin/waydroid" && restricted()) {
        qCInfo(waydroidLog) << "query restricted: live session or virtual machine";
        return {{"restricted", true}};
    }
    if (!QFileInfo(paths.executable).isExecutable()) {
        qCInfo(waydroidLog) << "Waydroid executable unavailable";
        return {{"missing", true}};
    }
    Worker w{paths};
    const auto trace = qScopeGuard([&] {
        qCInfo(waydroidLog) << "query finished" << action << timer.elapsed() << "ms, failed" << !w.error.isEmpty()
                            << "status" << w.state.value("status").toString() << "managed" << w.state.value("managed").toBool()
                            << "image" << w.state.value("image").toString() << "storage" << w.state.contains("freeBytes")
                            << "apps" << (w.state.contains("apps") ? w.state.value("apps").toList().size() : -1);
    });
    w.environment(action == "local");
    if (action == "local") {
        w.storage();
        return w.state;
    }
    if (action != "probe") {
        if (action == "check")
            w.check();
        else if (action == "export")
            w.exportReport();
        else if (action == "factory")
            w.factoryReset();
        else if (action != "read" && action != "details")
            w.apply(action, args);
        if (w.error.isEmpty() && action != "details") {
            w.storage();
        }
        if (w.error.isEmpty() && action != "check" && action != "export")
            w.details();
        if (w.error.isEmpty() && action == "set") {
            for (qsizetype i = 0; i < args.size(); i += 2) {
                if (!w.state.contains(args.at(i)) || w.state.value(args.at(i)) != args.at(i + 1))
                    w.error = "Property not applied";
            }
        }
        if (w.error.isEmpty() && action == "display") {
            for (qsizetype i = 0; i < display.size(); ++i) {
                if (w.state.value(display.at(i)) != args.at(i))
                    w.error = "Display settings not applied";
            }
        }
    }
    if (!w.error.isEmpty())
        return {{"error", w.error}};
    return w.state;
}
}
