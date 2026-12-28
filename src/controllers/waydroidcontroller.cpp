#include "waydroidcontroller.h"
#include "../helpers/waydroid.h"

#include <KAuth/Action>
#include <KAuth/ExecuteJob>
#include <KLocalizedString>
#include <QFutureWatcher>
#include <QGuiApplication>
#include <QRegularExpression>
#include <QWindow>
#include <QtConcurrentRun>

static void mergeLocalData(QVariantMap &target, const QVariantMap &source)
{
    if (target.value("channelId") == source.value("channelId")
        && target.value("build") == source.value("build")
        && target.value("vendorBuild") == source.value("vendorBuild")) {
        for (const auto &key : {"available", "builds", "update", "vendorUpdate"}) {
            if (source.contains(key))
                target.insert(key, source.value(key));
        }
    }
    for (const auto &key : {"freeBytes", "dataBytes", "partial"}) {
        if (source.contains(key))
            target.insert(key, source.value(key));
    }
}

WaydroidController::WaydroidController(QObject *parent)
    : QObject(parent)
{
    connect(this, &WaydroidController::changed, this, [this] {
        qCInfo(waydroidLog) << "published generation" << m_generation << "busy" << m_busy
                            << "session" << m_state.value("status").toString() << "storage" << m_state.contains("freeBytes")
                            << "apps loaded" << m_state.contains("apps") << "pending" << m_detailsPending
                            << "error" << !m_error.isEmpty();
    });
}

void WaydroidController::preload()
{
    qCInfo(waydroidLog) << "preload, cached" << !m_state.isEmpty();
    if (!m_state.isEmpty() || m_discovering || m_busy)
        return;

    // Local storage and session discovery run independently. Neither waits for
    // Android property reads or an application list before publishing results.
    auto *local = new QFutureWatcher<QVariantMap>(this);
    connect(local, &QFutureWatcher<QVariantMap>::finished, this, [this, local, generation = m_generation] {
        local->deleteLater();
        const auto data = local->result();
        if (generation != m_generation && (m_state.isEmpty() || m_state.contains("freeBytes"))) {
            qCInfo(waydroidLog) << "discarded local generation" << generation << "current" << m_generation;
            return;
        }
        if (m_state.isEmpty())
            m_state = data;
        else
            mergeLocalData(m_state, data);
        Q_EMIT changed();
    });
    local->setFuture(QtConcurrent::run([] { return Waydroid::query("local", {}); }));
    probe();
}

void WaydroidController::probe()
{
    if (!m_busy && !m_discovering)
        run("probe", {}, true);
    else
        qCInfo(waydroidLog) << "probe skipped, busy" << m_busy << "discovering" << m_discovering;
}

void WaydroidController::run(const QString &action, const QStringList &args, bool background)
{
    if (background)
        m_discovering = true;
    auto *watcher = new QFutureWatcher<QVariantMap>(this);
    connect(watcher, &QFutureWatcher<QVariantMap>::finished, this,
            [this, watcher, action, args, background, generation = m_generation] {
        watcher->deleteLater();
        auto data = watcher->result();
        // Keep the last Android details until the next stable session probe can refresh them.
        const auto status = data.value("status").toString();
        if ((status == "freezing" || (action == "probe" && m_state.value("status") == "freezing"
                                      && (status == "running" || status == "frozen")))
            && data.value("channelId") == m_state.value("channelId")
            && data.value("build") == m_state.value("build")
            && data.value("vendorBuild") == m_state.value("vendorBuild")) {
            for (auto it = m_state.cbegin(); it != m_state.cend(); ++it) {
                if (!data.contains(it.key()))
                    data.insert(it.key(), it.value());
            }
        }
        if (!background) {
            if (m_action == "upgrade" && !data.contains("error")
                && (data.value("build").toLongLong() < args.value(0).toLongLong()
                    || data.value("vendorBuild").toLongLong() < args.value(1).toLongLong()))
                data.insert("error", "Update not confirmed");
            finish(data);
            return;
        }
        m_discovering = false;
        if (generation != m_generation) {
            qCInfo(waydroidLog) << "discarded" << action << "generation" << generation << "current" << m_generation;
            return;
        }
        if (data.contains("error")) {
            qCInfo(waydroidLog) << "background failure" << action << "keeping cache" << !m_state.isEmpty();
            if (m_state.isEmpty() || m_detailsPending) {
                m_error = data.value("error").toString();
                Q_EMIT changed();
            }
            return;
        }
        if (action == "probe") {
            const bool stalled = status == "freezing" || data.value("managerUnavailable").toBool();
            m_failedManagerProbes = stalled ? qMin(3, m_failedManagerProbes + 1) : 0;
            data.remove("canRecover");
            if (m_failedManagerProbes == 3)
                data.insert("canRecover", true);
            bool refresh = false;
            for (auto it = data.cbegin(); it != data.cend(); ++it)
                refresh |= m_state.value(it.key()) != it.value();
            const bool active = status == "running" || status == "frozen";
            qCInfo(waydroidLog) << "probe changed" << refresh << "active" << active << "pending" << m_detailsPending;
            if (refresh) {
                if (m_state.isEmpty())
                    m_error.clear();
                mergeLocalData(data, m_state);
                m_state = data;
                m_detailsPending = active;
                if (status == "stopped")
                    m_restart = false;
                Q_EMIT changed();
            }
            if (active && (m_detailsPending || !m_state.contains("apps")) && !m_busy)
                run("details", {}, true);
            return;
        }
        mergeLocalData(data, m_state);
        if (m_detailsPending)
            m_error.clear();
        m_detailsPending = false;
        if (data.value("status") == "stopped")
            m_restart = false;
        m_state = data;
        Q_EMIT changed();
    });
    watcher->setFuture(QtConcurrent::run([action, args] { return Waydroid::query(action, args); }));
}

void WaydroidController::finish(QVariantMap data)
{
    m_busy = false;
    m_error = data.value("error").toString();
    if (m_error == "cancelled")
        m_error = i18n("Operation cancelled.");
    if (m_error.isEmpty()) {
        if (!data.value("managerUnavailable").toBool())
            m_failedManagerProbes = 0;
        if (m_action == "display" || m_action == "set" || m_action == "reset")
            m_restart = true;
        if (m_action == "restart" || data.value("status") == "stopped")
            m_restart = false;
        if ((m_action == "prefer" || m_action == "stop" || m_action == "set" || m_action == "read")
            && data.value("channelId") == m_state.value("channelId")
            && data.value("build") == m_state.value("build")
            && data.value("vendorBuild") == m_state.value("vendorBuild")) {
            for (const auto &key : {"available", "builds", "update", "vendorUpdate"}) {
                if (m_state.contains(key))
                    data.insert(key, m_state.value(key));
            }
        }
        if ((m_action == "check" || m_action == "export") && data.value("status") == m_state.value("status")) {
            for (auto it = data.cbegin(); it != data.cend(); ++it)
                m_state.insert(it.key(), it.value());
        } else {
            m_detailsPending = false;
            m_state = data;
        }
    }
    Q_EMIT changed();
}

void WaydroidController::manage(const QString &variant, const QStringList &args)
{
    const bool recover = m_action == "recover";
    if (!recover && (!m_state.value("managed").toBool() || !Waydroid::variants.contains(variant)
        || (m_action != "prefer" && m_state.value("status") != "stopped" && m_state.value("status") != "uninitialized"))) {
        finish({{"error", "Invalid image operation"}});
        return;
    }
    KAuth::Action action(recover ? "org.maui.settings.waydroid.recover" : "org.maui.settings.waydroid.manage");
    action.setHelperId("org.maui.settings.waydroid");
    action.setArguments({{"operation", m_action}, {"variant", variant}});
    action.setTimeout(3600000);
    if (auto *window = QGuiApplication::focusWindow())
        action.setParentWindow(window);
    auto *job = action.execute();
    m_job = job;
    connect(job, &KAuth::ExecuteJob::newData, this, [this](const QVariantMap &data) {
        static const QRegularExpression transfer(QStringLiteral(R"(\[Downloading\]\s*([0-9.]+) MB/([0-9.]+) MB\s*([0-9.]+\s*[kKMGT]?B/s))"));
        const auto match = transfer.match(data.value("progress").toString());
        if (match.hasMatch() && match.captured(2).toDouble() > 0) {
            m_percent = qBound(0, int(100 * match.captured(1).toDouble() / match.captured(2).toDouble()), 100);
            m_progress = QStringLiteral("%1%  •  %2 / %3 MB  •  %4")
                .arg(m_percent).arg(match.captured(1), match.captured(2), match.captured(3));
            Q_EMIT progressChanged();
        }
    });
    connect(job, &KJob::result, this, [this, job, args] {
        qCInfo(waydroidLog) << "KAuth result" << m_action << "code" << job->error();
        m_job = nullptr;
        if (job->error()) {
            const auto detail = job->errorText().isEmpty() ? job->errorString() : job->errorText();
            finish({{"error", detail.isEmpty() ? QStringLiteral("KAuth error %1").arg(job->error()) : detail}});
            return;
        }
        // A toolbar save can include Android properties after the privileged image preference.
        if (m_action == "prefer" && args.size() > 1) {
            m_action = "set";
            run("set", args.mid(1), false);
        } else {
            run("read", args, false);
        }
    });
    qCInfo(waydroidLog) << "KAuth start" << m_action;
    job->start();
}

void WaydroidController::cancel()
{
    if (m_job && m_action != "prefer" && m_action != "remove")
        m_job->kill(KJob::EmitResult);
}

void WaydroidController::request(const QString &action, const QStringList &arguments)
{
    if (m_busy || (action == "recover" && !m_state.value("canRecover").toBool()))
        return;
    qCInfo(waydroidLog) << "request" << action << "generation" << m_generation + 1;
    ++m_generation;
    m_busy = true;
    m_action = action;
    m_progress.clear();
    m_percent = -1;
    m_error.clear();
    Q_EMIT progressChanged();
    Q_EMIT changed();
    if (action == "recover") {
        manage({}, {});
    } else if (Waydroid::imageActions.contains(action)) {
        const bool select = action == "change" || action == "install" || action == "prefer"
            || (action == "repair" && m_state.value("image").toString().isEmpty());
        manage(select ? arguments.value(0) : m_state.value("image").toString(), arguments);
    } else {
        run(action, arguments, false);
    }
}
