#pragma once
#include <QDBusConnection>
#include <QDBusMessage>

namespace Waydroid
{
inline QDBusMessage probeManager(int timeout = 1500)
{
    auto message = QDBusMessage::createMethodCall("id.waydro.Container", "/ContainerManager",
                                                "id.waydro.ContainerManager", "GetSession");
    message.setAutoStartService(false);
    return QDBusConnection::systemBus().call(message, QDBus::Block, timeout);
}

inline bool managerUnavailable(const QDBusMessage &reply)
{
    return reply.errorName() == "org.freedesktop.DBus.Error.NoReply"
        || reply.errorName() == "org.freedesktop.DBus.Error.ServiceUnknown"
        || reply.errorName() == "org.freedesktop.DBus.Error.NameHasNoOwner";
}
}
