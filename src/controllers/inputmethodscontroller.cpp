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
#include <QMap>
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

QString localizedInputMethodText(const QString &text, const QString &id)
{
    if (text.isEmpty()) return text;
    static const QMap<QString, KLocalizedString> translations{
        {QStringLiteral("Candidates per page"), ki18n("Candidates per page")},
        {QStringLiteral("Enable emoji in hint"), ki18n("Enable emoji in hint")},
        {QStringLiteral("Enable emoji in quickphrase"), ki18n("Enable emoji in quickphrase")},
        {QStringLiteral("Choose key modifier"), ki18n("Choose key modifier")},
        {QStringLiteral("Enable hint by default"), ki18n("Enable hint by default")},
        {QStringLiteral("Use new compose behavior"), ki18n("Use new compose behavior")},
        {QStringLiteral("Show preedit when composing, and commit dead key if there is no matching sequence."), ki18n("Show preedit when composing, and commit dead key if there is no matching sequence.")},
        {QStringLiteral("Spell"), ki18n("Spell")},
        {QStringLiteral("Type special characters with long press"), ki18n("Type special characters with long press")},
        {QStringLiteral("Applications disabled for long press"), ki18n("Applications disabled for long press")},
        {QStringLiteral("Long Press behavior"), ki18n("Long Press behavior")},
        {QStringLiteral("Initial Mode"), ki18n("Initial Mode")},
        {QStringLiteral("Shared Input State"), ki18n("Shared Input State")},
        {QStringLiteral("Vertical candidate list"), ki18n("Vertical candidate list")},
        {QStringLiteral("Expand Usage (Requires vertical candidate list)"), ki18n("Expand Usage (Requires vertical candidate list)")},
        {QStringLiteral("Fix embedded preedit cursor at the beginning of the preedit"), ki18n("Fix embedded preedit cursor at the beginning of the preedit")},
        {QStringLiteral("Configuration Tool"), ki18n("Configuration Tool")},
        {QStringLiteral("Dictionary Tool"), ki18n("Dictionary Tool")},
        {QStringLiteral("Add Word"), ki18n("Add Word")},
        {QStringLiteral("About Mozc"), ki18n("About Mozc")},
        {QStringLiteral("Follow Global Configuration"), ki18n("Follow Global Configuration")},
        {QStringLiteral("All"), ki18n("All")},
        {QStringLiteral("Program"), ki18n("Program")},
        {QStringLiteral("No"), ki18n("No")},
        {QStringLiteral("Always"), ki18n("Always")},
        {QStringLiteral("On Focus"), ki18n("On Focus")},
        {QStringLiteral("Hotkey"), ki18n("Hotkey")},
        {QStringLiteral("Direct"), ki18n("Direct")},
        {QStringLiteral("Hiragana"), ki18n("Hiragana")},
        {QStringLiteral("Full Katakana"), ki18n("Full Katakana")},
        {QStringLiteral("Half ASCII"), ki18n("Half ASCII")},
        {QStringLiteral("Full ASCII"), ki18n("Full ASCII")},
        {QStringLiteral("Half Katakana"), ki18n("Half Katakana")},
        {QStringLiteral("Shuangpin Profile"), ki18n("Shuangpin Profile")},
        {QStringLiteral("Show current shuangpin mode"), ki18n("Show current shuangpin mode")},
        {QStringLiteral("Candidates Per Page"), ki18n("Candidates Per Page")},
        {QStringLiteral("Show English Candidates"), ki18n("Show English Candidates")},
        {QStringLiteral("Show symbol candidates"), ki18n("Show symbol candidates")},
        {QStringLiteral("Show Chaizi candidates"), ki18n("Show Chaizi candidates")},
        {QStringLiteral("Enable more Characters after Unicode CJK Extension B"), ki18n("Enable more Characters after Unicode CJK Extension B")},
        {QStringLiteral("Show stroke candidates when typing with h(一), s(丨), p(丿), n(㇏), z(𠃍)"), ki18n("Show stroke candidates when typing with h(一), s(丨), p(丿), n(㇏), z(𠃍)")},
        {QStringLiteral("Enable Cloud Pinyin"), ki18n("Enable Cloud Pinyin")},
        {QStringLiteral("Configure Cloud Pinyin"), ki18n("Configure Cloud Pinyin")},
        {QStringLiteral("Cloud Pinyin Candidate Order"), ki18n("Cloud Pinyin Candidate Order")},
        {QStringLiteral("Show animation when Cloud Pinyin is loading"), ki18n("Show animation when Cloud Pinyin is loading")},
        {QStringLiteral("Always show Cloud Pinyin place holder"), ki18n("Always show Cloud Pinyin place holder")},
        {QStringLiteral("Preedit Mode"), ki18n("Preedit Mode")},
        {QStringLiteral("Show complete pinyin in preedit"), ki18n("Show complete pinyin in preedit")},
        {QStringLiteral("Enable Prediction"), ki18n("Enable Prediction")},
        {QStringLiteral("Keep the current typed text for next input prediction"), ki18n("Keep the current typed text for next input prediction")},
        {QStringLiteral("Keep the current typed text for future prediction."), ki18n("Keep the current typed text for future prediction.")},
        {QStringLiteral("Number of Predictions"), ki18n("Number of Predictions")},
        {QStringLiteral("Backspace behavior on prediction"), ki18n("Backspace behavior on prediction")},
        {QStringLiteral("Action when switching input method"), ki18n("Action when switching input method")},
        {QStringLiteral("Learning"), ki18n("Learning")},
        {QStringLiteral("Use Keypad as Selection key"), ki18n("Use Keypad as Selection key")},
        {QStringLiteral("Use BackSpace to cancel the selection"), ki18n("Use BackSpace to cancel the selection")},
        {QStringLiteral("Number of Sentences"), ki18n("Number of Sentences")},
        {QStringLiteral("Number of Phrase Candidates"), ki18n("Number of Phrase Candidates")},
        {QStringLiteral("Set to 0 will show all candidates."), ki18n("Set to 0 will show all candidates.")},
        {QStringLiteral("Prompt long word length when input length over (0 for disable)"), ki18n("Prompt long word length when input length over (0 for disable)")},
        {QStringLiteral("Manage Dictionaries"), ki18n("Manage Dictionaries")},
        {QStringLiteral("Manage Custom Phrase"), ki18n("Manage Custom Phrase")},
        {QStringLiteral("Punctuation"), ki18n("Punctuation")},
        {QStringLiteral("Configure Simplified/Traditional Chinese Conversion"), ki18n("Configure Simplified/Traditional Chinese Conversion")},
        {QStringLiteral("Use V to trigger quickphrase"), ki18n("Use V to trigger quickphrase")},
        {QStringLiteral("Quick Phrase"), ki18n("Quick Phrase")},
        {QStringLiteral("Regular expression to trigger quick phrase"), ki18n("Regular expression to trigger quick phrase")},
        {QStringLiteral("Enter quickphrase mode when current input matches any regular expression from the list."), ki18n("Enter quickphrase mode when current input matches any regular expression from the list.")},
        {QStringLiteral("Fuzzy Pinyin"), ki18n("Fuzzy Pinyin")},
        {QStringLiteral("Common Typo"), ki18n("Common Typo")},
        {QStringLiteral("Match Letter in lower case"), ki18n("Match Letter in lower case")},
        {QStringLiteral("Inner Segment (xian -> xi'an)"), ki18n("Inner Segment (xian -> xi'an)")},
        {QStringLiteral("Inner Segment for Short Pinyin (qie -> qi'e)"), ki18n("Inner Segment for Short Pinyin (qie -> qi'e)")},
        {QStringLiteral("Match partial finals (e -> en, eng, ei)"), ki18n("Match partial finals (e -> en, eng, ei)")},
        {QStringLiteral("Match partial shuangpin if input length is longer than 4"), ki18n("Match partial shuangpin if input length is longer than 4")},
        {QStringLiteral("Correction Layout"), ki18n("Correction Layout")},
        {QStringLiteral("Do not show"), ki18n("Do not show")},
        {QStringLiteral("Composing pinyin"), ki18n("Composing pinyin")},
        {QStringLiteral("Commit preview"), ki18n("Commit preview")},
        {QStringLiteral("Only Clear candidates"), ki18n("Only Clear candidates")},
        {QStringLiteral("Clear candidates & backspace"), ki18n("Clear candidates & backspace")},
        {QStringLiteral("Backspace when not using on-screen keyboard"), ki18n("Backspace when not using on-screen keyboard")},
        {QStringLiteral("Clear"), ki18n("Clear")},
        {QStringLiteral("Commit current preedit"), ki18n("Commit current preedit")},
        {QStringLiteral("Commit default selection"), ki18n("Commit default selection")},
        {QStringLiteral("GB Standard"), ki18n("GB Standard")},
        {QStringLiteral("Custom"), ki18n("Custom")},
        {QStringLiteral("None"), ki18n("None")},
        {QStringLiteral("Ziranma"), ki18n("Ziranma")},
        {QStringLiteral("MS"), ki18n("MS")},
        {QStringLiteral("Ziguang"), ki18n("Ziguang")},
        {QStringLiteral("ABC"), ki18n("ABC")},
        {QStringLiteral("Zhongwenzhixing"), ki18n("Zhongwenzhixing")},
        {QStringLiteral("PinyinJiajia"), ki18n("PinyinJiajia")},
        {QStringLiteral("Xiaohe"), ki18n("Xiaohe")},
    };
    const auto translation = translations.constFind(text);
    if (translation != translations.cend()) return translation.value().toString();

    const QByteArray source = text.toUtf8();
    const QByteArray domain = id == QLatin1String("pinyin") || id == QLatin1String("shuangpin")
        ? QByteArrayLiteral("fcitx5-chinese-addons") : (QStringLiteral("fcitx5-") + id).toUtf8();
    const QString translated = ki18nd(domain.constData(), source.constData()).toString();
    return translated != text ? translated : ki18nd("fcitx5", source.constData()).toString();
}

QVariantMap localizedInputMethodOption(QVariantMap option, const QString &id)
{
    for (const auto &field : {QStringLiteral("name"), QStringLiteral("help")})
        option[field] = localizedInputMethodText(option.value(field).toString(), id);
    QVariantList choices;
    for (const auto &item : option.value(QStringLiteral("choices")).toList()) {
        auto choice = item.toMap();
        choice[QStringLiteral("label")] = localizedInputMethodText(choice.value(QStringLiteral("label")).toString(), id);
        choices.append(choice);
    }
    option[QStringLiteral("choices")] = choices;
    return option;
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
        for (auto &option : m_options)
            option = localizedInputMethodOption(option.toMap(), m_configurationId);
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
        if (!reply.isError() && reply.value() && method == QStringLiteral("RenameGroup")) Q_EMIT groupRenamed();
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
void InputMethodsController::renameGroup(const QString &oldName, const QString &newName)
{ mutate(QStringLiteral("RenameGroup"), {oldName, newName}, false); }
void InputMethodsController::selectGroup(const QString &name)
{ mutate(QStringLiteral("SelectGroup"), {name}, false); }

void InputMethodsController::applyOptions(const QVariantMap &changes)
{ mutate(QStringLiteral("SetOptions"), {m_configurationId, changes}, true); }
