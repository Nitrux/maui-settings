#include "aboutinfo.h"
#include "audiocontroller.h"
#include "displayscontroller.h"
#include "flatpakpermissionscontroller.h"
#include "graphicsmodecontroller.h"

#include <QCoreApplication>
#include <QFile>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>
#include <QThreadPool>
#include <QTimer>
#include <memory>

class StartupDiscoveryTest : public QObject
{
    Q_OBJECT
private:
    std::unique_ptr<QTemporaryDir> m_directory;
    QByteArray m_path;

    QString path(const QString &name) const { return m_directory->filePath(name); }

    void installProbe(const QString &name, const QByteArray &output)
    {
        QFile file(path(name));
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write("#!/bin/sh\nprintf started >> \"$PROBE_LOG\"\n/bin/sleep 0.2\nprintf '%s' '");
        file.write(output);
        file.write("'\n");
        file.close();
        QVERIFY(file.setPermissions(QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner));
    }

private Q_SLOTS:
    void audioPollingStopsAndResumes()
    {
        installProbe(QStringLiteral("pw-dump"), QByteArray("[]"));
        AudioController controller;
        QSignalSpy refreshed(&controller, &AudioController::sinksChanged);
        controller.start();
        QCOMPARE(refreshed.count(), 1);
        controller.stop();
        QTest::qWait(1100);
        QCOMPARE(refreshed.count(), 1);
        controller.start();
        QCOMPARE(refreshed.count(), 2);
        controller.stop();
    }

    void init()
    {
        m_directory = std::make_unique<QTemporaryDir>();
        QVERIFY(m_directory->isValid());
        m_path = qgetenv("PATH");
        qputenv("PATH", m_directory->path().toUtf8());
        qputenv("PROBE_LOG", path(QStringLiteral("probes.log")).toUtf8());
        installProbe(QStringLiteral("lspci"), "0000:00:02.0 VGA compatible controller: Test GPU\n");
        installProbe(QStringLiteral("flatpak"), "");
        installProbe(QStringLiteral("envycontrol"), "integrated");
        installProbe(QStringLiteral("hyprscreend"), "");
        installProbe(QStringLiteral("hyprctl"), R"([{"name":"TEST-1","description":"Test display","width":1920,"height":1080,"refreshRate":60,"scale":1,"availableModes":["1920x1080@60Hz"]}])");
    }

    void cleanup()
    {
        QThreadPool::globalInstance()->waitForDone();
        qputenv("PATH", m_path);
        qunsetenv("PROBE_LOG");
        m_directory.reset();
    }

    void constructorsAndGettersDoNotLaunchProbes()
    {
        AboutInfo about;
        DisplaysController displays;
        FlatpakPermissionsController flatpak;
        GraphicsModeController graphics;
        for (int i = 0; i < 3; ++i)
        {
            about.frameworkVersions();
            about.cpuModel();
            about.cpuArchitecture();
            about.graphicsDevices();
        }
        QTest::qWait(50);
        QVERIFY(!QFile::exists(path(QStringLiteral("probes.log"))));
        QVERIFY(!about.active());
        QVERIFY(displays.monitors().isEmpty());
        QVERIFY(flatpak.applications().isEmpty());
    }

    void displayDiscoveryKeepsTheEventLoopRunning()
    {
        DisplaysController displays;
        QSignalSpy changed(&displays, &DisplaysController::monitorsChanged);
        bool eventDelivered = false;
        QObject timerOwner;
        QTimer::singleShot(0, &timerOwner, [&eventDelivered]() { eventDelivered = true; });
        displays.reload();
        QCOMPARE(changed.count(), 0);
        QTRY_VERIFY(eventDelivered);
        QTRY_COMPARE(changed.count(), 1);
        QCOMPARE(displays.monitors().size(), 1);
        QCOMPARE(displays.monitors().first().toMap().value(QStringLiteral("name")).toString(), QStringLiteral("TEST-1"));
    }

    void aboutPublishesHardwareWithoutRepeatedProbes()
    {
        AboutInfo about;
        QSignalSpy changed(&about, &AboutInfo::informationChanged);
        about.setActive(true);
        QCOMPARE(changed.count(), 0);
        QTRY_COMPARE(changed.count(), 1);
        about.setActive(false);
        QCOMPARE(about.graphicsDevices().size(), 1);
        for (int i = 0; i < 3; ++i)
        {
            about.cpuModel();
            about.frameworkVersions();
        }
        about.setActive(true);
        about.setActive(false);
        QTest::qWait(50);
        QCOMPARE(changed.count(), 1);
        QFile log(path(QStringLiteral("probes.log")));
        QVERIFY(log.open(QIODevice::ReadOnly));
        QCOMPARE(log.readAll(), QByteArray("started"));
    }

    void destroyedControllerDoesNotReceiveLateResults()
    {
        auto displays = std::make_unique<DisplaysController>();
        displays->reload();
        displays.reset();
        // Wait for the detached query to finish, then dispatch any pending delivery.
        QThreadPool::globalInstance()->waitForDone();
        QCoreApplication::processEvents();
    }
};

int main(int argc, char **argv)
{
    QTemporaryDir home;
    if (!home.isValid())
        return 1;
    qputenv("HOME", home.path().toUtf8());
    qputenv("XDG_CONFIG_HOME", home.filePath(QStringLiteral("config")).toUtf8());
    qputenv("XDG_DATA_HOME", home.filePath(QStringLiteral("data")).toUtf8());
    QCoreApplication app(argc, argv);
    StartupDiscoveryTest test;
    return QTest::qExec(&test, argc, argv);
}

#include "startupdiscoverytest.moc"
