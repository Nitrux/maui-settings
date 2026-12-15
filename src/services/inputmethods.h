// SPDX-License-Identifier: BSD-3-Clause
#pragma once

#include <QObject>
#include <QVariantMap>
#include <QStringList>
#include <QDBusContext>

class InputMethods : public QObject, protected QDBusContext
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.maui.Settings.InputMethods1")
public:
    explicit InputMethods(QObject *parent = nullptr);
public Q_SLOTS:
    QVariantMap State() const;
    bool Select(const QString &id);
    bool SetEnabled(const QString &id, bool enabled);
    bool AddGroup(const QString &name);
    bool RenameGroup(const QString &oldName, const QString &newName);
    bool SelectGroup(const QString &name);
    QVariantMap Configuration(const QString &id);
    bool SetOptions(const QString &id, const QVariantMap &changes);
    bool SetOption(const QString &id, const QString &path, const QString &value);
Q_SIGNALS:
    void Changed();
private:
    void refresh();
    void refreshStep(int step);
    void finishRefresh(const QString &error = {});
    QVariantMap m_state;
    QVariantMap m_nextState;
    QString m_group;
    QString m_owner;
    QString m_publishedOwner;
    QString m_publishedGroup;
    QStringList m_enabled;
    bool m_refreshing = false;
    bool m_refreshAgain = false;
};
