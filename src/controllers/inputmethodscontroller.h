// SPDX-License-Identifier: BSD-3-Clause
#pragma once
#include <QObject>
#include <QVariantList>
#include <QStringList>

class InputMethodsController : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QStringList groups MEMBER m_groups NOTIFY groupsChanged)
    Q_PROPERTY(QString group MEMBER m_group NOTIFY changed)
    Q_PROPERTY(bool available MEMBER m_available NOTIFY changed)
    Q_PROPERTY(bool busy MEMBER m_busy NOTIFY changed)
    Q_PROPERTY(QVariantList methods MEMBER m_methods NOTIFY methodsChanged)
    Q_PROPERTY(QVariantList allMethods MEMBER m_allMethods NOTIFY allMethodsChanged)
    Q_PROPERTY(QVariantList options MEMBER m_options NOTIFY optionsChanged)
    Q_PROPERTY(QString error MEMBER m_error NOTIFY changed)
    Q_PROPERTY(QString configurationId MEMBER m_configurationId NOTIFY changed)
public:
    explicit InputMethodsController(QObject *parent = nullptr);
    Q_INVOKABLE void addGroup(const QString &name);
    Q_INVOKABLE void renameGroup(const QString &oldName, const QString &newName);
    Q_INVOKABLE void selectGroup(const QString &name);
    Q_INVOKABLE void setEnabled(const QString &id, bool enabled);
    Q_INVOKABLE void configure(const QString &id);
    Q_INVOKABLE void applyOptions(const QVariantMap &changes);
    Q_INVOKABLE void setOption(const QString &path, const QString &value);
public Q_SLOTS:
    void refresh();
Q_SIGNALS:
    void changed();
    void optionsChanged();
    void methodsChanged();
    void allMethodsChanged();
    void groupsChanged();
    void groupAdded();
    void groupRenamed();
    void optionsSaved();
private:
    void mutate(const QString &method, const QVariantList &arguments, bool reloadOptions);
    bool m_available = false;
    bool m_busy = false;
    bool m_refreshing = false;
    quint64 m_configurationRequest = 0;
    QVariantList m_methods, m_allMethods, m_options;
    QString m_error, m_configurationId, m_group;
    QStringList m_groups;
};
