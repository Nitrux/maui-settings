#pragma once
#include <QLoggingCategory>
#include <QVariantMap>
#include <QStringList>
#include <functional>

Q_DECLARE_LOGGING_CATEGORY(waydroidLog)

namespace Waydroid
{
struct Paths {
    QString work = "/var/lib/waydroid";
    QString preference = "/etc/maui-settings/waydroid.conf";
    QString channels = "/usr/share/waydroid-extra/channels.cfg";
    QString executable = "/usr/bin/waydroid";
    QString data;
    QString downloads;
    std::function<QString()> session;
};

inline const QStringList variants = {"VANILLA", "GAPPS", "FOSS"};
inline const QStringList imageActions = {"prefer", "install", "change", "upgrade", "repair", "remove"};
using Progress = std::function<void(const QString &)>;
using Cancelled = std::function<bool()>;
QString manage(const QString &action, const QString &variant, const Progress &progress,
               const Cancelled &cancelled, const Paths &paths = {});
bool restricted();
bool restrictedHost(const QString &boot, const QString &cpu, const QString &product);
qint64 latestBuild(const QByteArray &metadata, QString &error);
QString sessionStatus(const QMap<QString, QString> &session);
QVariantList applications(const QString &output, const QString &dataDir);
bool validProperty(const QString &key, const QString &value);
QVariantMap query(const QString &action, const QStringList &arguments, const Paths &paths = {});
}
