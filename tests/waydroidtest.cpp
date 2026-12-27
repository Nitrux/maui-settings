#include "../src/helpers/waydroid.h"

#include <QFile>
#include <QSettings>
#include <QTemporaryDir>
#include <QTest>

class WaydroidTest final : public QObject
{
    Q_OBJECT
    QTemporaryDir temp;
    Waydroid::Paths paths;
    QString config;
    QString system;

    static void write(const QString &path, const QByteArray &data)
    {
        QFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly));
        QCOMPARE(file.write(data), data.size());
    }

    static QByteArray read(const QString &path)
    {
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly))
            return {};
        return file.readAll();
    }

    void fake(const QByteArray &body)
    {
        write(paths.executable, "#!/bin/sh\nset -e\ncd \"$(dirname \"$0\")\"\n" + body);
        QVERIFY(QFile::setPermissions(paths.executable, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner));
    }

    QString manage(const QString &action, const QString &variant = "GAPPS")
    {
        return Waydroid::manage(action, variant, [](const QString &) {}, [] { return false; }, paths);
    }

private Q_SLOTS:
    void init()
    {
        QVERIFY(temp.isValid());
        paths.session = [] { return QStringLiteral("stopped"); };
        paths.work = temp.filePath(QString::fromLatin1(QTest::currentTestFunction()));
        paths.executable = paths.work + "/fake";
        paths.preference = paths.work + "/settings/waydroid.conf";
        paths.channels = paths.work + "/channels.cfg";
        paths.data = paths.work + "/data";
        paths.downloads = paths.work;
        config = paths.work + "/waydroid.cfg";
        system = paths.work + "/images/system.img";
        QVERIFY(QDir().mkpath(paths.work + "/images"));
        QVERIFY(QDir().mkpath(paths.work + "/rootfs"));
        QVERIFY(QDir().mkpath(paths.data));
        write(config, "[waydroid]\nsystem_ota = https://example.org/system/lineage/waydroid_x86_64/GAPPS.json\n"
                      "vendor_ota = https://example.org/vendor/waydroid_x86_64/MAINLINE.json\n"
                      "system_datetime = 1\nvendor_datetime = 1\n");
        write(system, "GAPPS");
        write(paths.work + "/images/vendor.img", "vendor");
        fake("echo 'Session: STOPPED'\n");
    }

    void preferenceAndRemoval()
    {
        QCOMPARE(manage("prefer", "FOSS"), QString());
        const auto state = Waydroid::query("probe", {}, paths);
        QCOMPARE(state.value("preferred").toString(), QString("FOSS"));
        QCOMPARE(state.value("image").toString(), QString("GAPPS"));
        QCOMPARE(manage("remove"), QString());
        QVERIFY(!QFile::exists(config));
        QVERIFY(!QFile::exists(system));
        QVERIFY(QFileInfo(paths.data).isDir());
        QCOMPARE(Waydroid::query("probe", {}, paths).value("preferred").toString(), QString("FOSS"));
    }

    void successfulChange()
    {
        fake("echo \"$@\" > args\nsed -i 's/GAPPS/VANILLA/' waydroid.cfg\n");
        QCOMPARE(manage("change", "VANILLA"), QString());
        QVERIFY(read(paths.work + "/args").contains("-c https://example.org/system -r lineage -v https://example.org/vendor"));
        QVERIFY(read(paths.preference).contains("VANILLA"));
    }

    void errorDetails()
    {
        paths.session = [] { return QStringLiteral("running"); };
        fake("echo 'Failed to access IPlatform service' >&2\nexit 1\n");
        QCOMPARE(Waydroid::query("read", {}, paths).value("error").toString(), QString("Failed to access IPlatform service"));
        fake("echo 'WayDroid session is stopped' >&2\n");
        QCOMPARE(Waydroid::query("read", {}, paths).value("error").toString(), QString("WayDroid session is stopped"));
    }

    void sessionProbe()
    {
        QCOMPARE(Waydroid::sessionStatus({{"state", "FREEZING"}}), QString("freezing"));
        QCOMPARE(Waydroid::sessionStatus({{"state", "FROZEN"}}), QString("frozen"));
        QCOMPARE(Waydroid::sessionStatus({{"state", "RUNNING"}}), QString("running"));
        QCOMPARE(Waydroid::sessionStatus({{"state", "STOPPED"}}), QString("stopped"));
        QCOMPARE(Waydroid::sessionStatus({}), QString("stopped"));
        QCOMPARE(Waydroid::sessionStatus({{"state", "STARTING"}}), QString("unknown"));
    }

    void offlineDiscovery()
    {
        fake("touch invoked\nexit 1\n");
        int calls = 0;
        paths.session = [&] { ++calls; return QStringLiteral("unknown"); };
        const auto local = Waydroid::query("local", {}, paths);
        QCOMPARE(calls, 0);
        QCOMPARE(local.value("image").toString(), QString("GAPPS"));
        QCOMPARE(local.value("variants").toStringList(), Waydroid::variants);
        QVERIFY(local.value("imageBytes").toLongLong() > 0);
        QVERIFY(local.contains("dataBytes"));
        QVERIFY(local.contains("freeBytes"));
        const auto probe = Waydroid::query("probe", {}, paths);
        QCOMPARE(calls, 1);
        QCOMPARE(probe.value("status").toString(), QString("unknown"));
        QVERIFY(!probe.contains("error"));
        QVERIFY(!Waydroid::query("read", {}, paths).contains("error"));
        paths.session = [] { return Waydroid::sessionStatus({{"state", "FREEZING"}}); };
        QCOMPARE(Waydroid::query("read", {}, paths).value("status").toString(), QString("freezing"));
        QVERIFY(!QFile::exists(paths.work + "/invoked"));
    }

    void failedChange()
    {
        const auto old = read(config);
        fake("echo changed > images/system.img\necho partial > waydroid.cfg\necho 'ERROR: broken download'\nexit 1\n");
        QCOMPARE(manage("change", "VANILLA"), QString("broken download"));
        QCOMPARE(read(system), QByteArray("GAPPS"));
        QCOMPARE(read(config), old);
        QVERIFY(!QFile::exists(paths.preference));
    }

    void repair()
    {
        fake("grep -q 'system_datetime = 0' waydroid.cfg\ngrep -q 'vendor_datetime = 0' waydroid.cfg\n"
             "sed -i 's/datetime = 0/datetime = 2/g' waydroid.cfg\necho repaired > images/vendor.img\n");
        QVERIFY(QFile::remove(paths.work + "/images/vendor.img"));
        QCOMPARE(manage("repair"), QString());
        QVERIFY(read(config).contains("vendor_datetime = 2"));
    }

    void repairAfterRootReplacement()
    {
        write(paths.data + "/example", "preserved");
        write(paths.work + "/fixture.cfg", read(config));
        QVERIFY(QFile::remove(config));
        fake("test \"$PATH\" = /usr/sbin:/usr/bin:/sbin:/bin\n"
             "echo \"$@\" > args\nmkdir -p rootfs images\ncp fixture.cfg waydroid.cfg\n"
             "echo system > images/system.img\necho vendor > images/vendor.img\n");
        QVERIFY(!manage("repair").isEmpty());
        QVERIFY(!QFile::exists(paths.work + "/args"));
        QVERIFY(QFile::remove(system));
        QVERIFY(QFile::remove(paths.work + "/images/vendor.img"));
        QVERIFY(QDir(paths.work).rmdir("rootfs"));
        const auto before = Waydroid::query("probe", {}, paths);
        QCOMPARE(before.value("status").toString(), QString("uninitialized"));
        QVERIFY(before.value("hasData").toBool());
        QCOMPARE(before.value("imageBytes").toLongLong(), 0LL);
        QVERIFY(before.value("managed").toBool());
        QVERIFY(before.value("image").toString().isEmpty());
        QCOMPARE(manage("repair"), QString());
        QCOMPARE(read(paths.work + "/args").trimmed(), QByteArray("init -s GAPPS"));
        QCOMPARE(read(paths.data + "/example"), QByteArray("preserved"));
        QVERIFY(Waydroid::query("probe", {}, paths).value("installed").toBool());
    }

    void externalImages()
    {
        write(config, read(config) + "images_path=/external\n");
        QVERIFY(!manage("remove").isEmpty());
        QVERIFY(!manage("prefer", "INVALID").isEmpty());
        QVERIFY(!manage("shell").isEmpty());
        QVERIFY(QFile::exists(system));
    }

    void backupAndDiagnostics()
    {
        write(paths.data + "/example", "private");
        auto state = Waydroid::query("factory", {}, paths);
        QCOMPARE(read(state.value("file").toString() + "/data/example"), QByteArray("private"));
        state = Waydroid::query("export", {}, paths);
        const auto report = read(state.value("file").toString());
        QVERIFY(report.contains("kernel"));
        QVERIFY(!report.contains("private"));
    }

    void channels()
    {
        QString error;
        QCOMPARE(Waydroid::latestBuild(R"({"response":[{"datetime":2},{"datetime":1}]})", error), 2);
        QCOMPARE(Waydroid::latestBuild(R"({"response":[]})", error), 0);
        QVERIFY(error.isEmpty());
        Waydroid::latestBuild("invalid", error);
        QVERIFY(!error.isEmpty());
    }

    void restricted()
    {
        QVERIFY(Waydroid::restrictedHost("quiet boot=casper", {}, {}));
        QVERIFY(Waydroid::restrictedHost({}, "hypervisor", {}));
        QVERIFY(Waydroid::restrictedHost({}, {}, "VirtualBox"));
        QVERIFY(!Waydroid::restrictedHost("quiet", {}, {}));
    }

    void saveProperties()
    {
        paths.session = [] { return QStringLiteral("running"); };
        fake("if [ \"$2\" = set ]; then echo \"$4\" > \"$3\"; elif [ -f \"$3\" ]; then cat \"$3\"; fi\n");
        const auto invalid = Waydroid::query("set", {"suspend", "false", "width", "invalid"}, paths);
        QVERIFY(invalid.contains("error"));
        QVERIFY(!QFile::exists(paths.work + "/persist.waydroid.suspend"));
        const auto saved = Waydroid::query("set", {"suspend", "false", "width", "1080", "fake_wifi", "org.example"}, paths);
        QVERIFY2(!saved.contains("error"), qPrintable(saved.value("error").toString()));
        QCOMPARE(saved.value("suspend").toString(), QString("false"));
        QCOMPARE(saved.value("width").toString(), QString("1080"));
        QCOMPARE(saved.value("fake_wifi").toString(), QString("org.example"));
    }

    void properties()
    {
        QVERIFY(!Waydroid::validProperty("fake_wifi", QString(92, 'a')));
        QVERIFY(Waydroid::validProperty("fake_wifi", "org.*,com.example"));
        QVERIFY(!Waydroid::validProperty("width", "10000"));
        QVERIFY(!Waydroid::validProperty("unknown", "true"));
        QVERIFY(Waydroid::validProperty("height_padding", "20"));
        const auto apps = Waydroid::applications("Name: Browser\npackageName: org.example.browser\n", paths.data);
        QCOMPARE(apps.first().toMap().value("package").toString(), QString("org.example.browser"));
    }

    void progressAndCancellation()
    {
        fake("echo partial > images/system.img\necho '[Downloading] 12.5 MB/50 MB   2 kB/s'\nexec sleep 3\n");
        QString progress;
        const auto result = Waydroid::manage("change", "VANILLA", [&](const QString &line) { progress = line; },
                                             [&] { return !progress.isEmpty(); }, paths);
        QCOMPARE(result, QString("cancelled"));
        QVERIFY(progress.contains("12.5 MB/50 MB"));
        QCOMPARE(read(system), QByteArray("GAPPS"));
    }
};

QTEST_GUILESS_MAIN(WaydroidTest)
#include "waydroidtest.moc"
