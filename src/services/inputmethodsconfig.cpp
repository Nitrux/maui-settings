// SPDX-License-Identifier: BSD-3-Clause
#include "inputmethods.h"
#include <QDBusArgument>
#include <QDBusMessage>
#include <QMap>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMetaType>
#include <QDBusError>
#include <QDBusReply>
#include <QDBusVariant>
#include <KLocalizedString>
#include <functional>

namespace {
struct GroupItem { QString id; QString layout; bool operator==(const GroupItem &) const = default; };
QDBusArgument &operator<<(QDBusArgument &a, const GroupItem &v)
{ a.beginStructure(); a << v.id << v.layout; a.endStructure(); return a; }
const QDBusArgument &operator>>(const QDBusArgument &a, GroupItem &v)
{ a.beginStructure(); a >> v.id >> v.layout; a.endStructure(); return a; }
using GroupItems = QList<GroupItem>;

QDBusMessage call(const QString &owner, const QString &method, const QVariantList &args = {})
{
    auto message = QDBusMessage::createMethodCall(owner, QStringLiteral("/controller"),
        QStringLiteral("org.fcitx.Fcitx.Controller1"), method);
    message.setArguments(args);
    message.setAutoStartService(false);
    return QDBusConnection::sessionBus().call(message, QDBus::Block, 1500);
}
QVariant decode(const QVariant &v)
{
    if (v.metaType() == QMetaType::fromType<QDBusVariant>()) return decode(v.value<QDBusVariant>().variant());
    if (v.metaType() == QMetaType::fromType<QDBusArgument>()) return decode(qdbus_cast<QVariantMap>(v));
    if (v.metaType() == QMetaType::fromType<QVariantMap>()) {
        auto map = v.toMap();
        for (auto it = map.begin(); it != map.end(); ++it) it.value() = decode(it.value());
        return map;
    }
    return v;
}
QVariant valueAt(QVariant value, const QStringList &path)
{
    for (const auto &name : path) value = value.toMap().value(name);
    return value;
}
void setAt(QVariantMap &values, const QStringList &path, const QVariant &value)
{
    if (path.size() == 1) { values[path.first()] = value; return; }
    auto child = values.value(path.first()).toMap();
    setAt(child, path.mid(1), value);
    values[path.first()] = child;
}
struct Option { QString name, type, description; QVariant defaultValue; QVariantMap properties; };
using Types = QMap<QString, QList<Option>>;
}
Q_DECLARE_METATYPE(GroupItem)
Q_DECLARE_METATYPE(GroupItems)

bool InputMethods::SetEnabled(const QString &id, bool enabled)
{
    static const bool registered = [] { qDBusRegisterMetaType<GroupItem>(); qDBusRegisterMetaType<GroupItems>(); return true; }();
    Q_UNUSED(registered)
    const auto fail = [this](const QString &error) {
        if (calledFromDBus()) sendErrorReply(QDBusError::Failed, error.isEmpty() ? i18n("Invalid response from Fcitx 5") : error);
        return false;
    };
    bool installed = false;
    for (const auto &method : m_state.value(QStringLiteral("allMethods")).toList())
        installed |= method.toMap().value(QStringLiteral("id")).toString() == id;
    if (!m_state.value(QStringLiteral("available")).toBool() || !installed)
        return fail(i18n("Input method is unavailable"));
    const auto group = call(m_publishedOwner, QStringLiteral("CurrentInputMethodGroup"));
    if (group.type() != QDBusMessage::ReplyMessage || group.signature() != QStringLiteral("s"))
        return fail(group.errorMessage());
    const QString name = group.arguments().first().toString();
    const auto info = call(m_publishedOwner, QStringLiteral("InputMethodGroupInfo"), {name});
    if (info.type() != QDBusMessage::ReplyMessage || info.signature() != QStringLiteral("sa(ss)"))
        return fail(info.errorMessage());
    auto items = qdbus_cast<GroupItems>(info.arguments().at(1));
    if (items.isEmpty()) return fail(i18n("Input method group is empty"));
    if (!enabled && items.first().id == id) return fail(i18n("The direct keyboard input method must remain enabled"));
    bool found = false;
    for (const auto &item : items) found |= item.id == id;
    if (enabled && !found) items.append(GroupItem{id, QString()});
    if (!enabled) {
        for (qsizetype i = items.size(); i-- > 1;)
            if (items.at(i).id == id) items.removeAt(i);
    }
    const auto reply = call(m_publishedOwner, QStringLiteral("SetInputMethodGroupInfo"),
        {name, info.arguments().first(), QVariant::fromValue(items)});
    if (reply.type() == QDBusMessage::ErrorMessage) return fail(reply.errorMessage());
    refresh();
    return true;
}

QVariantMap InputMethods::Configuration(const QString &id)
{
    const auto fail = [this](const QString &error) {
        if (calledFromDBus()) sendErrorReply(QDBusError::Failed, error.isEmpty() ? i18n("Invalid response from Fcitx 5") : error);
        return QVariantMap();
    };
    if (!m_state.value(QStringLiteral("available")).toBool()) return fail(i18n("Input method is unavailable"));
    if (!id.isEmpty()) {
        bool configurable = false;
        for (const auto &item : m_state.value(QStringLiteral("allMethods")).toList()) {
            const auto method = item.toMap();
            configurable |= method.value(QStringLiteral("id")).toString() == id && method.value(QStringLiteral("configurable")).toBool();
        }
        if (!configurable) return fail(i18n("This input method has no configurable options"));
    }
    const QString uri = id.isEmpty() ? QStringLiteral("fcitx://config/global") : QStringLiteral("fcitx://config/inputmethod/") + id;
    const auto reply = call(m_publishedOwner, QStringLiteral("GetConfig"), {uri});
    if (reply.type() != QDBusMessage::ReplyMessage || reply.signature() != QStringLiteral("va(sa(sssva{sv}))"))
        return fail(reply.errorMessage().isEmpty() ? i18n("Invalid response from Fcitx 5") : reply.errorMessage());
    const QVariantMap values = decode(reply.arguments().first()).toMap();
    const auto descriptions = qvariant_cast<QDBusArgument>(reply.arguments().at(1));
    Types types;
    QString rootType;
    descriptions.beginArray();
    while (!descriptions.atEnd()) {
        QString name;
        descriptions.beginStructure(); descriptions >> name;
        if (rootType.isEmpty()) rootType = name;
        QList<Option> options;
        descriptions.beginArray();
        while (!descriptions.atEnd()) {
            Option option;
            QDBusVariant fallback;
            QVariantMap properties;
            descriptions.beginStructure();
            descriptions >> option.name >> option.type >> option.description >> fallback >> properties;
            descriptions.endStructure();
            option.defaultValue = decode(fallback.variant());
            option.properties = decode(properties).toMap();
            options.append(option);
        }
        descriptions.endArray(); descriptions.endStructure();
        types.insert(name, options);
    }
    descriptions.endArray();
    QVariantList options;
    std::function<void(const QString &, QStringList, QStringList)> flatten;
    flatten = [&](const QString &type, QStringList path, QStringList ancestors) {
        if (ancestors.contains(type)) return;
        ancestors.append(type);
        for (const auto &option : types.value(type)) {
            auto optionPath = path; optionPath.append(option.name);
            if (types.contains(option.type)) { flatten(option.type, optionPath, ancestors); continue; }
            const auto props = option.properties;
            QVariant value = valueAt(values, optionPath);
            if (!value.isValid()) value = option.defaultValue;
            QString kind = option.type;
            QVariantList choices;
            const auto enums = props.value(QStringLiteral("Enum")).toMap();
            const auto labels = props.value(QStringLiteral("EnumI18n")).toMap();
            for (int i = 0; enums.contains(QString::number(i)); ++i) {
                const auto key = QString::number(i);
                choices.append(QVariantMap{{QStringLiteral("value"), enums.value(key)},
                    {QStringLiteral("label"), labels.value(key, enums.value(key))}});
            }
            if (!choices.isEmpty()) kind = QStringLiteral("Enum");
            if (kind == QStringLiteral("List|Key") || kind == QStringLiteral("List|String")) {
                QStringList lines;
                const auto map = value.toMap();
                for (int i = 0; map.contains(QString::number(i)); ++i) lines.append(map.value(QString::number(i)).toString());
                value = lines.join(QLatin1Char('\n'));
            } else if (value.metaType() == QMetaType::fromType<QVariantMap>() || kind == QStringLiteral("External")) {
                kind = QStringLiteral("Unsupported");
            }
            options.append(QVariantMap{{QStringLiteral("path"), optionPath.join(QLatin1Char('/'))},
                {QStringLiteral("name"), option.description}, {QStringLiteral("kind"), kind},
                {QStringLiteral("value"), value.toString()}, {QStringLiteral("choices"), choices},
                {QStringLiteral("minimum"), props.value(QStringLiteral("IntMin"), QString())},
                {QStringLiteral("maximum"), props.value(QStringLiteral("IntMax"), QString())},
                {QStringLiteral("help"), props.value(QStringLiteral("Tooltip"), QString())}});
        }
    };
    flatten(rootType, {}, {});
    return {{QStringLiteral("uri"), uri}, {QStringLiteral("raw"), values}, {QStringLiteral("options"), options}};
}

bool InputMethods::SetOption(const QString &id, const QString &path, const QString &value)
{
    return SetOptions(id, {{path, value}});
}

bool InputMethods::SetOptions(const QString &id, const QVariantMap &changes)
{
    const auto config = Configuration(id);
    if (config.isEmpty()) return false;
    auto values = config.value(QStringLiteral("raw")).toMap();
    for (auto change = changes.cbegin(); change != changes.cend(); ++change) {
        const QString path = change.key();
        const QString value = change.value().toString();
        QVariant stored = value;
        bool found = false;
        for (const auto &item : config.value(QStringLiteral("options")).toList()) {
            const auto option = item.toMap();
            if (option.value(QStringLiteral("path")).toString() != path) continue;
            const auto kind = option.value(QStringLiteral("kind")).toString();
            found = kind != QStringLiteral("Unsupported");
            if (kind == QStringLiteral("Boolean")) found = value == QStringLiteral("True") || value == QStringLiteral("False");
            if (kind == QStringLiteral("Enum")) {
                found = false;
                for (const auto &choice : option.value(QStringLiteral("choices")).toList())
                    found |= choice.toMap().value(QStringLiteral("value")).toString() == value;
            }
            if (kind == QStringLiteral("Integer")) {
                bool valid;
                const auto number = value.toLongLong(&valid);
                found = valid && (option.value(QStringLiteral("minimum")).toString().isEmpty() || number >= option.value(QStringLiteral("minimum")).toLongLong())
                    && (option.value(QStringLiteral("maximum")).toString().isEmpty() || number <= option.value(QStringLiteral("maximum")).toLongLong());
            }
            if (kind == QStringLiteral("List|Key") || kind == QStringLiteral("List|String")) {
                QVariantMap lines;
                for (const auto &line : value.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) lines[QString::number(lines.size())] = line;
                stored = lines;
            }
            break;
        }
        if (!found) {
            if (calledFromDBus()) sendErrorReply(QDBusError::InvalidArgs, i18n("Invalid input method option value"));
            return false;
        }
        setAt(values, path.split(QLatin1Char('/')), stored);
    }
    const auto reply = call(m_publishedOwner, QStringLiteral("SetConfig"),
        {config.value(QStringLiteral("uri")), QVariant::fromValue(QDBusVariant(QVariant::fromValue(values)))});
    if (reply.type() == QDBusMessage::ErrorMessage) {
        if (calledFromDBus()) sendErrorReply(QDBusError::Failed, reply.errorMessage());
        return false;
    }
    return true;
}

bool InputMethods::SelectGroup(const QString &name)
{
    const auto fail = [this](const QString &error) {
        if (calledFromDBus()) sendErrorReply(QDBusError::Failed,
            error.isEmpty() ? i18n("Invalid response from Fcitx 5") : error);
        refresh();
        return false;
    };
    if (!m_state.value(QStringLiteral("available")).toBool()) return fail(i18n("Input method is unavailable"));
    const auto groups = call(m_publishedOwner, QStringLiteral("InputMethodGroups"));
    if (groups.type() != QDBusMessage::ReplyMessage || groups.signature() != QStringLiteral("as")) return fail(groups.errorMessage());
    if (!qdbus_cast<QStringList>(groups.arguments().first()).contains(name)) return fail(i18n("Input method group is unavailable"));
    const auto reply = call(m_publishedOwner, QStringLiteral("SwitchInputMethodGroup"), {name});
    if (reply.type() != QDBusMessage::ReplyMessage) return fail(reply.errorMessage());
    refresh();
    return true;
}

bool InputMethods::AddGroup(const QString &requestedName)
{
    static const bool registered = [] { qDBusRegisterMetaType<GroupItem>(); qDBusRegisterMetaType<GroupItems>(); return true; }();
    Q_UNUSED(registered)
    const QString name = requestedName.trimmed();
    const auto fail = [this](const QString &error) {
        if (calledFromDBus()) sendErrorReply(QDBusError::Failed,
            error.isEmpty() ? i18n("Invalid response from Fcitx 5") : error);
        refresh();
        return false;
    };
    if (!m_state.value(QStringLiteral("available")).toBool()) return fail(i18n("Input method is unavailable"));
    if (name.isEmpty()) return fail(i18n("Enter a group name"));
    const auto groups = call(m_publishedOwner, QStringLiteral("InputMethodGroups"));
    if (groups.type() != QDBusMessage::ReplyMessage || groups.signature() != QStringLiteral("as")) return fail(groups.errorMessage());
    if (qdbus_cast<QStringList>(groups.arguments().first()).contains(name)) return fail(i18n("An input method group with this name already exists"));
    const auto current = call(m_publishedOwner, QStringLiteral("CurrentInputMethodGroup"));
    if (current.type() != QDBusMessage::ReplyMessage || current.signature() != QStringLiteral("s")) return fail(current.errorMessage());
    const auto info = call(m_publishedOwner, QStringLiteral("InputMethodGroupInfo"), {current.arguments().first()});
    if (info.type() != QDBusMessage::ReplyMessage || info.signature() != QStringLiteral("sa(ss)")) return fail(info.errorMessage());
    const auto items = qdbus_cast<GroupItems>(info.arguments().at(1));
    if (items.isEmpty()) return fail(i18n("Input method group is empty"));
    const auto added = call(m_publishedOwner, QStringLiteral("AddInputMethodGroup"), {name});
    if (added.type() != QDBusMessage::ReplyMessage) return fail(added.errorMessage());
    // Keep the user's direct keyboard layout instead of imposing a US layout.
    const GroupItems baseline{items.first()};
    const auto configured = call(m_publishedOwner, QStringLiteral("SetInputMethodGroupInfo"),
        {name, info.arguments().first(), QVariant::fromValue(baseline)});
    if (configured.type() != QDBusMessage::ReplyMessage) {
        call(m_publishedOwner, QStringLiteral("RemoveInputMethodGroup"), {name});
        return fail(configured.errorMessage());
    }
    return SelectGroup(name);
}


bool InputMethods::RenameGroup(const QString &oldName, const QString &requestedName)
{
    static const bool registered = [] { qDBusRegisterMetaType<GroupItem>(); qDBusRegisterMetaType<GroupItems>(); return true; }();
    Q_UNUSED(registered)
    const QString name = requestedName.trimmed();
    const QString owner = m_publishedOwner;
    const auto fail = [this](const QString &error) {
        if (calledFromDBus()) sendErrorReply(QDBusError::Failed,
            error.isEmpty() ? i18n("Could not rename input method group") : error);
        refresh();
        return false;
    };
    if (!m_state.value(QStringLiteral("available")).toBool()) return fail(i18n("Input method is unavailable"));
    if (name.isEmpty()) return fail(i18n("Enter a group name"));
    const auto groups = call(owner, QStringLiteral("InputMethodGroups"));
    if (groups.type() != QDBusMessage::ReplyMessage || groups.signature() != QStringLiteral("as")) return fail(groups.errorMessage());
    const auto names = qdbus_cast<QStringList>(groups.arguments().first());
    if (!names.contains(oldName)) return fail(i18n("Input method group is unavailable"));
    if (name == oldName) return true;
    if (names.contains(name)) return fail(i18n("An input method group with this name already exists"));
    const auto currentGroup = call(owner, QStringLiteral("CurrentInputMethodGroup"));
    if (currentGroup.type() != QDBusMessage::ReplyMessage || currentGroup.signature() != QStringLiteral("s")) return fail(currentGroup.errorMessage());
    if (currentGroup.arguments().first().toString() != oldName) return fail(i18n("Input method group changed; try again"));
    const auto currentMethod = call(owner, QStringLiteral("CurrentInputMethod"));
    if (currentMethod.type() != QDBusMessage::ReplyMessage || currentMethod.signature() != QStringLiteral("s")) return fail(currentMethod.errorMessage());
    const QString selectedMethod = currentMethod.arguments().first().toString();
    const auto info = call(owner, QStringLiteral("InputMethodGroupInfo"), {oldName});
    if (info.type() != QDBusMessage::ReplyMessage || info.signature() != QStringLiteral("sa(ss)")) return fail(info.errorMessage());
    const auto items = qdbus_cast<GroupItems>(info.arguments().at(1));
    if (items.isEmpty()) return fail(i18n("Input method group is empty"));
    const auto fullInfo = call(owner, QStringLiteral("FullInputMethodGroupInfo"), {oldName});
    if (fullInfo.type() != QDBusMessage::ReplyMessage || fullInfo.arguments().size() < 3
        || !fullInfo.signature().startsWith(QStringLiteral("sss"))) return fail(fullInfo.errorMessage());
    if (fullInfo.arguments().first().toString() != oldName
        || fullInfo.arguments().at(2).toString() != info.arguments().first().toString()) return fail(QString());
    const QString defaultMethod = fullInfo.arguments().at(1).toString();

    const auto added = call(owner, QStringLiteral("AddInputMethodGroup"), {name});
    if (added.type() != QDBusMessage::ReplyMessage) return fail(added.errorMessage());
    const auto rollback = [&](const QString &error) {
        // Keep the copy if the daemon disappears or the original cannot be reselected.
        const auto active = call(owner, QStringLiteral("CurrentInputMethodGroup"));
        if (active.type() != QDBusMessage::ReplyMessage || active.signature() != QStringLiteral("s")) return fail(error);
        if (active.arguments().first().toString() == name) {
            const auto restored = call(owner, QStringLiteral("SwitchInputMethodGroup"), {oldName});
            if (restored.type() != QDBusMessage::ReplyMessage) return fail(error);
            call(owner, QStringLiteral("SetCurrentIM"), {selectedMethod});
        }
        const auto remaining = call(owner, QStringLiteral("InputMethodGroups"));
        if (remaining.type() != QDBusMessage::ReplyMessage || remaining.signature() != QStringLiteral("as")
            || !qdbus_cast<QStringList>(remaining.arguments().first()).contains(oldName)) return fail(error);
        const auto restoredGroup = call(owner, QStringLiteral("CurrentInputMethodGroup"));
        if (restoredGroup.type() != QDBusMessage::ReplyMessage || restoredGroup.signature() != QStringLiteral("s")
            || restoredGroup.arguments().first().toString() == name) return fail(error);
        call(owner, QStringLiteral("RemoveInputMethodGroup"), {name});
        call(owner, QStringLiteral("Save"));
        return fail(error);
    };
    const auto configured = call(owner, QStringLiteral("SetInputMethodGroupInfo"),
        {name, info.arguments().first(), QVariant::fromValue(items)});
    if (configured.type() != QDBusMessage::ReplyMessage) return rollback(configured.errorMessage());
    const auto copied = call(owner, QStringLiteral("InputMethodGroupInfo"), {name});
    if (copied.type() != QDBusMessage::ReplyMessage || copied.signature() != QStringLiteral("sa(ss)")) return rollback(copied.errorMessage());
    if (copied.arguments().first().toString() != info.arguments().first().toString()
        || qdbus_cast<GroupItems>(copied.arguments().at(1)) != items) return rollback(QString());
    const auto switched = call(owner, QStringLiteral("SwitchInputMethodGroup"), {name});
    if (switched.type() != QDBusMessage::ReplyMessage) return rollback(switched.errorMessage());
    if (!defaultMethod.isEmpty() && defaultMethod != selectedMethod) {
        const auto restoredDefault = call(owner, QStringLiteral("SetCurrentIM"), {defaultMethod});
        if (restoredDefault.type() != QDBusMessage::ReplyMessage) return rollback(restoredDefault.errorMessage());
    }
    const auto restoredMethod = call(owner, QStringLiteral("SetCurrentIM"), {selectedMethod});
    if (restoredMethod.type() != QDBusMessage::ReplyMessage) return rollback(restoredMethod.errorMessage());
    const auto active = call(owner, QStringLiteral("CurrentInputMethodGroup"));
    const auto selected = call(owner, QStringLiteral("CurrentInputMethod"));
    if (active.type() != QDBusMessage::ReplyMessage || active.signature() != QStringLiteral("s")
        || active.arguments().first().toString() != name
        || selected.type() != QDBusMessage::ReplyMessage || selected.signature() != QStringLiteral("s")
        || selected.arguments().first().toString() != selectedMethod) return rollback(QString());
    const auto copiedFullInfo = call(owner, QStringLiteral("FullInputMethodGroupInfo"), {name});
    if (copiedFullInfo.type() != QDBusMessage::ReplyMessage || copiedFullInfo.arguments().size() < 3
        || !copiedFullInfo.signature().startsWith(QStringLiteral("sss"))
        || copiedFullInfo.arguments().at(1).toString() != defaultMethod) return rollback(QString());
    // Remove the original only after verifying the complete copy and current selection.
    const auto removed = call(owner, QStringLiteral("RemoveInputMethodGroup"), {oldName});
    if (removed.type() != QDBusMessage::ReplyMessage) return fail(removed.errorMessage());
    const auto remaining = call(owner, QStringLiteral("InputMethodGroups"));
    if (remaining.type() != QDBusMessage::ReplyMessage || remaining.signature() != QStringLiteral("as")) return fail(remaining.errorMessage());
    const auto remainingNames = qdbus_cast<QStringList>(remaining.arguments().first());
    if (remainingNames.contains(oldName) || !remainingNames.contains(name)) return fail(QString());
    const auto saved = call(owner, QStringLiteral("Save"));
    if (saved.type() != QDBusMessage::ReplyMessage) return fail(saved.errorMessage());
    refresh();
    return true;
}
