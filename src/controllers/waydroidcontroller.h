#pragma once

#include <QObject>
#include <QPointer>
#include <QStringList>
#include <QVariantMap>

namespace KAuth { class ExecuteJob; }

class WaydroidController final : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantMap state READ state NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY changed)

    Q_PROPERTY(QString progress MEMBER m_progress NOTIFY progressChanged)
    Q_PROPERTY(int percent MEMBER m_percent NOTIFY progressChanged)
    Q_PROPERTY(bool restartNeeded MEMBER m_restart NOTIFY changed)
    Q_PROPERTY(QString action MEMBER m_action NOTIFY changed)

public:
    explicit WaydroidController(QObject *parent = nullptr);
    QVariantMap state() const { return m_state; }
    bool busy() const { return m_busy; }
    QString error() const { return m_error; }
    Q_INVOKABLE void request(const QString &action, const QStringList &arguments = {});

    void preload();
    Q_INVOKABLE void cancel();
    Q_INVOKABLE void probe();

Q_SIGNALS:
    void progressChanged();
    void changed();

private:
    void run(const QString &action, const QStringList &args, bool background);
    void finish(QVariantMap data);
    void manage(const QString &variant, const QStringList &args);
    QPointer<KAuth::ExecuteJob> m_job;
    quint64 m_generation = 0;
    bool m_busy = false;
    bool m_discovering = false;
    int m_failedManagerProbes = 0;
    bool m_detailsPending = false;
    QString m_action;
    QString m_progress;
    int m_percent = -1;
    bool m_restart = false;
    QVariantMap m_state;
    QString m_error;
};
