// SPDX-License-Identifier: BSD-3-Clause
#include "inputmethods.h"

#include <QCoreApplication>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusReply>
#include <QDBusError>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusServiceWatcher>
#include <QTimer>
#include <QLocale>
#include <KLocalizedString>

namespace {
QDBusMessage request(const QString &method, const QString &service, const QVariantList &arguments = {})
{
    auto message = QDBusMessage::createMethodCall(service,
        QStringLiteral("/controller"), QStringLiteral("org.fcitx.Fcitx.Controller1"), method);
    message.setArguments(arguments);
    message.setAutoStartService(false);
    return message;
}
QString shortLabel(const QString &id, const QString &language)
{
    const QMap<QString, QString> locales{{QStringLiteral("keyboard-us"), QStringLiteral("en_US")},
        {QStringLiteral("keyboard-gb"), QStringLiteral("en_GB")},
        {QStringLiteral("keyboard-latam"), QStringLiteral("es_MX")},
        {QStringLiteral("keyboard-br"), QStringLiteral("pt_BR")},
        {QStringLiteral("keyboard-jp"), QStringLiteral("ja_JP")},
        {QStringLiteral("pinyin"), QStringLiteral("zh_CN")}, {QStringLiteral("mozc"), QStringLiteral("ja_JP")}};
    QString code = locales.value(id, language);
    if (id.startsWith(QStringLiteral("keyboard-")) && !locales.contains(id)) {
        const QString territory = id.mid(9).section(QLatin1Char('-'), 0, 0).toUpper();
        if (territory.size() == 2) code = language.section(QLatin1Char('_'), 0, 0) + QLatin1Char('_') + territory;
    }
    const QLocale locale(code);
    return locale.language() == QLocale::C ? language.left(2) : QString(locale.name()).replace(QLatin1Char('_'), QLatin1Char('-'));
}
bool succeeded(const QDBusMessage &reply, int count)
{
    return reply.type() == QDBusMessage::ReplyMessage && reply.arguments().size() == count;
}
}

InputMethods::InputMethods(QObject *parent) : QObject(parent)
{
    m_state = {{QStringLiteral("available"), false},
        {QStringLiteral("current"), QString()}, {QStringLiteral("methods"), QVariantList()}, {QStringLiteral("allMethods"), QVariantList()},
        {QStringLiteral("group"), QString()}, {QStringLiteral("groups"), QStringList()},
        {QStringLiteral("error"), i18n("Waiting for Fcitx 5")}};
    auto *watcher = new QDBusServiceWatcher(QStringLiteral("org.fcitx.Fcitx5"),
        QDBusConnection::sessionBus(), QDBusServiceWatcher::WatchForOwnerChange, this);
    connect(watcher, &QDBusServiceWatcher::serviceOwnerChanged, this, &InputMethods::refresh);
    // The controller does not publish current-method changes, including focus changes.
    auto *timer = new QTimer(this);
    timer->setInterval(1000);
    connect(timer, &QTimer::timeout, this, &InputMethods::refresh);
    timer->start();
    QTimer::singleShot(0, this, &InputMethods::refresh);
}

QVariantMap InputMethods::State() const { return m_state; }

void InputMethods::refresh()
{
    if (m_refreshing) { m_refreshAgain = true; return; }
    m_refreshing = true;
    m_enabled.clear();
    const QDBusReply<QString> owner = QDBusConnection::sessionBus().interface()->serviceOwner(
        QStringLiteral("org.fcitx.Fcitx5"));
    m_owner = owner.isValid() ? owner.value() : QString();
    m_nextState = {{QStringLiteral("available"), false},
        {QStringLiteral("current"), QString()}, {QStringLiteral("methods"), QVariantList()}, {QStringLiteral("allMethods"), QVariantList()},
        {QStringLiteral("group"), QString()}, {QStringLiteral("groups"), QStringList()},
        {QStringLiteral("error"), QString()}};
    if (m_owner.isEmpty()) {
        finishRefresh(i18n("Fcitx 5 is not running"));
        return;
    }
    refreshStep(0);
}

void InputMethods::finishRefresh(const QString &error)
{
    if (!error.isEmpty()) {
        m_nextState[QStringLiteral("available")] = false;
        m_nextState[QStringLiteral("current")] = QString();
        m_nextState[QStringLiteral("methods")] = QVariantList();
        m_nextState[QStringLiteral("allMethods")] = QVariantList();
        m_nextState[QStringLiteral("group")] = QString();
        m_nextState[QStringLiteral("groups")] = QStringList();
        m_nextState[QStringLiteral("error")] = error;
    }
    if (m_nextState.value(QStringLiteral("available")).toBool()) {
        m_publishedOwner = m_owner;
        m_publishedGroup = m_group;
    }
    m_refreshing = false;
    if (m_state != m_nextState) { m_state = m_nextState; Q_EMIT Changed(); }
    if (m_refreshAgain) {
        m_refreshAgain = false;
        QTimer::singleShot(0, this, &InputMethods::refresh);
    }
}

void InputMethods::refreshStep(int step)
{
    const QStringList calls{QStringLiteral("CurrentInputMethodGroup"),
        QStringLiteral("InputMethodGroupInfo"), QStringLiteral("AvailableInputMethods"),
        QStringLiteral("CurrentInputMethod"), QStringLiteral("CurrentInputMethodGroup"),
        QStringLiteral("InputMethodGroups")};
    auto message = request(calls.at(step), m_owner, step == 1 ? QVariantList{m_group} : QVariantList{});
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(message, 1500), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, step] {
        const QDBusMessage reply = watcher->reply();
        watcher->deleteLater();
        const QStringList signatures{QStringLiteral("s"), QStringLiteral("sa(ss)"),
            QStringLiteral("a(ssssssb)"), QStringLiteral("s"), QStringLiteral("s"), QStringLiteral("as")};
        if (!succeeded(reply, step == 1 ? 2 : 1) || reply.signature() != signatures.at(step)) {
            finishRefresh(reply.errorMessage().isEmpty()
                ? i18n("Invalid response from Fcitx 5") : reply.errorMessage());
            return;
        }
        if (step == 0) {
            m_group = reply.arguments().first().toString();
        } else if (step == 1) {
            const auto items = qvariant_cast<QDBusArgument>(reply.arguments().at(1));
            items.beginArray();
            while (!items.atEnd()) {
                QString id, layout;
                items.beginStructure(); items >> id >> layout; items.endStructure();
                m_enabled.append(id);
            }
            items.endArray();
        } else if (step == 2) {
            QMap<QString, QVariantMap> entries;
            const auto list = qvariant_cast<QDBusArgument>(reply.arguments().first());
            list.beginArray();
            while (!list.atEnd()) {
                QString id, name, nativeName, icon, label, language;
                bool configurable = false;
                list.beginStructure();
                list >> id >> name >> nativeName >> icon >> label >> language >> configurable;
                list.endStructure();
                entries.insert(id, {{QStringLiteral("id"), id}, {QStringLiteral("name"), name},
                    {QStringLiteral("nativeName"), nativeName}, {QStringLiteral("icon"), icon},
                    {QStringLiteral("label"), label}, {QStringLiteral("language"), language},
                    {QStringLiteral("shortLabel"), shortLabel(id, language)},
                    {QStringLiteral("configurable"), configurable}});
            }
            list.endArray();
            QVariantList allMethods;
            for (auto it = entries.cbegin(); it != entries.cend(); ++it)
                if (!it.key().startsWith(QStringLiteral("keyboard-")) || m_enabled.contains(it.key()))
                    allMethods.append(it.value());
            m_nextState[QStringLiteral("allMethods")] = allMethods;
            QVariantList methods;
            for (const auto &id : m_enabled)
                if (entries.contains(id)) methods.append(entries.value(id));
            m_nextState[QStringLiteral("methods")] = methods;
        } else if (step == 3) {
            m_nextState[QStringLiteral("current")] = reply.arguments().first().toString();
        } else if (step == 4) {
            // Do not publish a menu assembled from different input-method groups.
            if (reply.arguments().first().toString() != m_group) {
                m_refreshAgain = true;
                finishRefresh(i18n("Input method group changed during refresh"));
                return;
            }
            m_nextState[QStringLiteral("group")] = m_group;
        } else {
            m_nextState[QStringLiteral("groups")] = qdbus_cast<QStringList>(reply.arguments().first());
            m_nextState[QStringLiteral("available")] = true;
            finishRefresh();
            return;
        }
        refreshStep(step + 1);
    });
}

bool InputMethods::Select(const QString &id)
{
    bool enabled = false;
    for (const auto &method : m_state.value(QStringLiteral("methods")).toList())
        enabled |= method.toMap().value(QStringLiteral("id")).toString() == id;
    if (!m_state.value(QStringLiteral("available")).toBool() || !enabled) {
        if (calledFromDBus()) sendErrorReply(QDBusError::InvalidArgs, i18n("Input method is unavailable"));
        return false;
    }
    // Pin selection to the instance and group that supplied the displayed menu.
    auto groupRequest = request(QStringLiteral("CurrentInputMethodGroup"), m_publishedOwner);
    const auto group = QDBusConnection::sessionBus().call(groupRequest, QDBus::Block, 1500);
    if (!succeeded(group, 1) || group.arguments().first().toString() != m_publishedGroup) {
        if (calledFromDBus()) sendErrorReply(QDBusError::Failed, i18n("Input method group changed; try again"));
        refresh();
        return false;
    }
    auto selection = request(QStringLiteral("SetCurrentIM"), m_publishedOwner, {id});
    const auto reply = QDBusConnection::sessionBus().call(selection, QDBus::Block, 1500);
    if (!succeeded(reply, 0)) {
        if (calledFromDBus()) sendErrorReply(QDBusError::Failed, reply.errorMessage());
        return false;
    }
    refresh();
    return true;
}

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    KLocalizedString::setApplicationDomain("maui-settings");
    QCoreApplication::setApplicationName(QStringLiteral("maui-settings-input-methods"));
    auto bus = QDBusConnection::sessionBus();
    InputMethods service;
    if (!bus.registerObject(QStringLiteral("/InputMethods"), &service,
            QDBusConnection::ExportAllSlots | QDBusConnection::ExportAllSignals)
        || !bus.registerService(QStringLiteral("org.maui.Settings.InputMethods")))
        return 1;
    return app.exec();
}
