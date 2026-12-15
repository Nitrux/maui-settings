// SPDX-License-Identifier: BSD-3-Clause
#include "inputmethodscontroller.h"
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusServiceWatcher>
#include <QDBusVariant>
#include <QTimer>
#include <KLocalizedString>

namespace {
QDBusMessage request(const QString &method, const QVariantList &arguments = {})
{
    auto message = QDBusMessage::createMethodCall(QStringLiteral("org.maui.Settings.InputMethods"),
        QStringLiteral("/InputMethods"), QStringLiteral("org.maui.Settings.InputMethods1"), method);
    message.setArguments(arguments);
    return message;
}
QVariant decode(const QVariant &value)
{
    if (value.metaType() == QMetaType::fromType<QDBusVariant>())
        return decode(value.value<QDBusVariant>().variant());
    if (value.metaType() == QMetaType::fromType<QDBusArgument>()) {
        const auto argument = value.value<QDBusArgument>();
        if (argument.currentSignature() == QStringLiteral("a{sv}"))
            return decode(qdbus_cast<QVariantMap>(argument));
        if (argument.currentSignature() == QStringLiteral("as"))
            return qdbus_cast<QStringList>(argument);
        if (argument.currentSignature() == QStringLiteral("av"))
            return decode(qdbus_cast<QVariantList>(argument));
    }
    if (value.metaType() == QMetaType::fromType<QVariantMap>()) {
        auto map = value.toMap();
        for (auto it = map.begin(); it != map.end(); ++it) it.value() = decode(it.value());
        return map;
    }
    if (value.metaType() == QMetaType::fromType<QVariantList>()) {
        QVariantList list;
        for (const auto &item : value.toList()) list.append(decode(item));
        return list;
    }
    return value;
}
}

InputMethodsController::InputMethodsController(QObject *parent) : QObject(parent)
{
    auto bus = QDBusConnection::sessionBus();
    bus.connect(QStringLiteral("org.maui.Settings.InputMethods"), QStringLiteral("/InputMethods"),
        QStringLiteral("org.maui.Settings.InputMethods1"), QStringLiteral("Changed"), this, SLOT(refresh()));
    auto *watcher = new QDBusServiceWatcher(QStringLiteral("org.maui.Settings.InputMethods"), bus,
        QDBusServiceWatcher::WatchForOwnerChange, this);
    connect(watcher, &QDBusServiceWatcher::serviceOwnerChanged, this, &InputMethodsController::refresh);
    auto *timer = new QTimer(this);
    timer->setInterval(5000);
    connect(timer, &QTimer::timeout, this, &InputMethodsController::refresh);
    timer->start();
    refresh();
}

void InputMethodsController::refresh()
{
    if (m_refreshing) return;
    m_refreshing = true;
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(request(QStringLiteral("State"))), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher] {
        const QDBusPendingReply<QVariantMap> reply = *watcher;
        watcher->deleteLater();
        m_refreshing = false;
        const auto state = reply.isError() ? QVariantMap() : decode(reply.value()).toMap();
        const bool wasAvailable = m_available;
        m_available = state.value(QStringLiteral("available")).toBool();
        const auto groups = state.value(QStringLiteral("groups")).toStringList();
        m_group = state.value(QStringLiteral("group")).toString();
        if (m_groups != groups) { m_groups = groups; Q_EMIT groupsChanged(); }
        const auto methods = state.value(QStringLiteral("methods")).toList();
        const auto allMethods = state.value(QStringLiteral("allMethods")).toList();
        if (m_methods != methods) { m_methods = methods; Q_EMIT methodsChanged(); }
        if (m_allMethods != allMethods) { m_allMethods = allMethods; Q_EMIT allMethodsChanged(); }
        if (!m_available) {
            m_error = reply.isError() ? reply.error().message() : state.value(QStringLiteral("error")).toString();
            m_options.clear();
            ++m_configurationRequest;
            Q_EMIT optionsChanged();
        }
        Q_EMIT changed();
        if (!wasAvailable && m_available) configure(m_configurationId);
    });
}

void InputMethodsController::configure(const QString &id)
{
    m_configurationId = id;
    const auto serial = ++m_configurationRequest;
    m_options.clear();
    Q_EMIT optionsChanged();
    Q_EMIT changed();
    if (!m_available) return;
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(request(QStringLiteral("Configuration"), {id})), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, serial] {
        const QDBusPendingReply<QVariantMap> reply = *watcher;
        watcher->deleteLater();
        if (serial != m_configurationRequest) return;
        m_error = reply.isError() ? reply.error().message() : QString();
        m_options = reply.isError() ? QVariantList() : decode(reply.value()).toMap().value(QStringLiteral("options")).toList();
        Q_EMIT optionsChanged();
        Q_EMIT changed();
    });
}

void InputMethodsController::mutate(const QString &method, const QVariantList &arguments, bool reloadOptions)
{
    if (m_busy || !m_available) return;
    m_busy = true;
    Q_EMIT changed();
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(request(method, arguments)), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, reloadOptions, method] {
        const QDBusPendingReply<bool> reply = *watcher;
        watcher->deleteLater();
        m_busy = false;
        m_error = reply.isError() ? reply.error().message() : reply.value() ? QString() : i18n("Could not update input method settings");
        Q_EMIT changed();
        refresh();
        if (!reply.isError() && reply.value() && method == QStringLiteral("AddGroup")) Q_EMIT groupAdded();
        if (!reply.isError() && reply.value() && method == QStringLiteral("SetOptions")) Q_EMIT optionsSaved();
        if (reloadOptions && !reply.isError() && reply.value()) configure(m_configurationId);
    });
}

void InputMethodsController::setEnabled(const QString &id, bool enabled)
{ mutate(QStringLiteral("SetEnabled"), {id, enabled}, false); }
void InputMethodsController::setOption(const QString &path, const QString &value)
{ mutate(QStringLiteral("SetOption"), {m_configurationId, path, value}, true); }

void InputMethodsController::addGroup(const QString &name)
{ mutate(QStringLiteral("AddGroup"), {name}, false); }
void InputMethodsController::selectGroup(const QString &name)
{ mutate(QStringLiteral("SelectGroup"), {name}, false); }

void InputMethodsController::applyOptions(const QVariantMap &changes)
{ mutate(QStringLiteral("SetOptions"), {m_configurationId, changes}, true); }
