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
struct GroupItem { QString id; QString layout; };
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
    if (!m_state.value(QStringLiteral("available")).toBool() || !installed || id.startsWith(QStringLiteral("keyboard-")))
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
