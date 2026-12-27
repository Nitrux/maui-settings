#include "waydroid.h"
#include <KAuth/ActionReply>
#include <KAuth/HelperSupport>
#include <QObject>

class WaydroidHelper final : public QObject
{
    Q_OBJECT
public Q_SLOTS:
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
