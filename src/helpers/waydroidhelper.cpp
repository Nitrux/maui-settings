#include "waydroid.h"
#include "waydroidmanager.h"
#include <QDBusMetaType>
#include <QDBusReply>
#include <QProcess>
#include <QThread>
#include <KAuth/ActionReply>
#include <KAuth/HelperSupport>
#include <QObject>

class WaydroidHelper final : public QObject
{
    Q_OBJECT
public Q_SLOTS:
    KAuth::ActionReply recover(const QVariantMap &)
    {
        const auto failure = [](const QString &message) {
            auto reply = KAuth::ActionReply::HelperErrorReply();
            reply.setError(1002);
            reply.setErrorDescription(message);
            return reply;
        };
        using Session = QMap<QString, QString>;
        qDBusRegisterMetaType<Session>();
        const auto freezing = [](const QDBusMessage &message) {
            const QDBusReply<Session> reply = message;
            return reply.isValid() && reply.value().value("state") == "FREEZING";
        };
        // Automatic recovery may have finished during authorization.
        auto response = Waydroid::probeManager(3000);
        if (response.type() == QDBusMessage::ReplyMessage && !freezing(response))
            return KAuth::ActionReply::SuccessReply();
        if (!Waydroid::managerUnavailable(response) && !freezing(response))
            return failure(response.errorName() + ": " + response.errorMessage());

        QProcess service;
        auto env = QProcessEnvironment::systemEnvironment();
        env.insert("PATH", "/usr/sbin:/usr/bin:/sbin:/bin");
        service.setProcessEnvironment(env);
        service.setProcessChannelMode(QProcess::MergedChannels);
        service.start("/sbin/rc-service", {"waydroid-openrc", "restart"});
        if (!service.waitForFinished(60000))
            return failure("rc-service: " + service.errorString());
        if (service.exitStatus() != QProcess::NormalExit || service.exitCode() != 0) {
            const auto output = QString::fromUtf8(service.readAll()).trimmed();
            return failure(output.isEmpty() ? QStringLiteral("rc-service exit %1").arg(service.exitCode()) : output);
        }

        for (int attempt = 0; attempt < 10; ++attempt) {
            QThread::sleep(1);
            response = Waydroid::probeManager();
            if (response.type() == QDBusMessage::ReplyMessage && !freezing(response))
                return KAuth::ActionReply::SuccessReply();
            if (!Waydroid::managerUnavailable(response) && !freezing(response))
                break;
        }
        if (freezing(response))
            return failure(QStringLiteral("GetSession: FREEZING"));
        return failure(response.errorName() + ": " + response.errorMessage());
    }

    KAuth::ActionReply manage(const QVariantMap &arguments)
    {
        const auto error = Waydroid::manage(arguments.value("operation").toString(), arguments.value("variant").toString(),
            [](const QString &line) { KAuth::HelperSupport::progressStep(QVariantMap{{"progress", line}}); },
            [] { return KAuth::HelperSupport::isStopped(); });
        if (error.isEmpty())
            return KAuth::ActionReply::SuccessReply();
        auto reply = KAuth::ActionReply::HelperErrorReply();
        reply.setError(1001);
        reply.setErrorDescription(error);
        return reply;
    }
};

KAUTH_HELPER_MAIN("org.maui.settings.waydroid", WaydroidHelper)
#include "waydroidhelper.moc"
