#include "batterycontroller.h"

#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusObjectPath>
#include <QDBusReply>
#include <QDBusVariant>
#include <QDateTime>
#include <QFutureWatcher>
#include <QTimer>
#include <QtConcurrentRun>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <QtMath>

#include "mauikit_system_control.h"

namespace {
constexpr qint64 historyLifetime = 7 * 24 * 60 * 60;
constexpr qint64 minimumSampleInterval = 5 * 60;

QVariant dbusProperty(const QString &service,
                       const QString &path,
                       const QString &interfaceName,
                       const char *name,
                       const QDBusConnection &connection)
{
    QDBusInterface properties(service,
                               path,
                               QStringLiteral("org.freedesktop.DBus.Properties"),
                               connection);
    if (!properties.isValid())
        return {};

    const QDBusReply<QDBusVariant> reply = properties.call(
        QStringLiteral("Get"), interfaceName, QString::fromLatin1(name));
    return reply.isValid() ? reply.value().variant() : QVariant {};
}

QString technologyText(int value)
{
    switch (value) {
    case 1:
        return QStringLiteral("Lithium-ion");
    case 2:
        return QStringLiteral("Lithium-polymer");
    case 3:
        return QStringLiteral("Lithium iron phosphate");
    case 4:
        return QStringLiteral("Lead-acid");
    case 5:
        return QStringLiteral("Nickel-cadmium");
    case 6:
        return QStringLiteral("Nickel-metal hydride");
    default:
        return {};
    }
}

QString capacityLevelText(int value)
{
    switch (value) {
    case 1:
        return QStringLiteral("None");
    case 2:
        return QStringLiteral("Critical");
    case 3:
        return QStringLiteral("Low");
    case 4:
        return QStringLiteral("Normal");
    case 5:
        return QStringLiteral("High");
    case 6:
        return QStringLiteral("Full");
    default:
        return {};
    }
}

QString preferredBatteryPath(const QString &fallbackPath)
{
    const QStringList preferredPaths {
        QStringLiteral("/sys/class/power_supply/BAT0"),
        QStringLiteral("/sys/class/power_supply/BAT1")
    };

    for (const QString &path : preferredPaths) {
        QFile typeFile(path + QStringLiteral("/type"));
        if (!typeFile.open(QIODevice::ReadOnly))
            continue;

        if (QString::fromUtf8(typeFile.readAll()).trimmed() == QLatin1String("Battery"))
            return path;
    }

    return fallbackPath;
}
}

BatteryController::BatteryController(QObject *parent)
    : QObject(parent)
    , m_historyPath(QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation)
                    + QStringLiteral("/battery-history.json"))
{
    auto connection = QDBusConnection::systemBus();
    const QString upowerService = QStringLiteral("org.freedesktop.UPower");
    const QString propertiesInterface = QStringLiteral("org.freedesktop.DBus.Properties");
    const QString upowerInterface = QStringLiteral("org.freedesktop.UPower");
    const QString upowerPath = QStringLiteral("/org/freedesktop/UPower");

    connection.connect(upowerService,
                       QString(),
                       propertiesInterface,
                       "PropertiesChanged",
                       this,
                       SLOT(handlePropertiesChanged(QString,QVariantMap,QStringList)));
    connection.connect(upowerService,
                       upowerPath,
                       upowerInterface,
                       "Changed",
                       this,
                       SLOT(handleUpowerChanged()));
    connection.connect(upowerService,
                       upowerPath,
                       upowerInterface,
                       "DeviceAdded",
                       this,
                       SLOT(handleDeviceChanged(QDBusObjectPath)));
    connection.connect(upowerService,
                       upowerPath,
                       upowerInterface,
                       "DeviceRemoved",
                       this,
                       SLOT(handleDeviceChanged(QDBusObjectPath)));

    QTimer::singleShot(0, this, [this]() {
        loadHistory();
        Q_EMIT historyChanged();
        refresh();
    });
}

void BatteryController::handlePropertiesChanged(const QString &interfaceName,
                                             const QVariantMap &changedProperties,
                                             const QStringList &invalidatedProperties)
{
    Q_UNUSED(changedProperties)
    Q_UNUSED(invalidatedProperties)
    if (interfaceName == QStringLiteral("org.freedesktop.UPower.Device"))
        refresh();
}

void BatteryController::handleUpowerChanged()
{
    refresh();
}

void BatteryController::handleDeviceChanged(const QDBusObjectPath &devicePath)
{
    Q_UNUSED(devicePath)
    refresh();
}

bool BatteryController::available() const { return m_available; }
bool BatteryController::hasBattery() const { return m_hasBattery; }
int BatteryController::percentage() const { return m_percentage; }
QString BatteryController::state() const { return m_state; }
bool BatteryController::charging() const { return m_charging; }
bool BatteryController::pluggedIn() const { return m_pluggedIn; }
bool BatteryController::onBattery() const { return m_onBattery; }
qint64 BatteryController::timeToEmpty() const { return m_timeToEmpty; }
qint64 BatteryController::timeToFull() const { return m_timeToFull; }
int BatteryController::health() const { return m_health; }
QString BatteryController::capacityLevel() const { return m_capacityLevel; }
QString BatteryController::technology() const { return m_technology; }
double BatteryController::energy() const { return m_energy; }
double BatteryController::energyFull() const { return m_energyFull; }
double BatteryController::energyFullDesign() const { return m_energyFullDesign; }
double BatteryController::energyRate() const { return m_energyRate; }
double BatteryController::voltage() const { return m_voltage; }
int BatteryController::chargeCycles() const { return m_chargeCycles; }
QString BatteryController::vendor() const { return m_vendor; }
QString BatteryController::model() const { return m_model; }
QVariantList BatteryController::history() const { return historyVariantList(); }

void BatteryController::refresh()
{
    if (m_refreshRunning)
    {
        m_refreshPending = true;
        return;
    }
    m_refreshRunning = true;
    State state;
    state.available = m_available;
    state.hasBattery = m_hasBattery;
    state.percentage = m_percentage;
    state.state = m_state;
    state.charging = m_charging;
    state.pluggedIn = m_pluggedIn;
    state.onBattery = m_onBattery;
    state.timeToEmpty = m_timeToEmpty;
    state.timeToFull = m_timeToFull;
    state.health = m_health;
    state.capacityLevel = m_capacityLevel;
    state.technology = m_technology;
    state.energy = m_energy;
    state.energyFull = m_energyFull;
    state.energyFullDesign = m_energyFullDesign;
    state.energyRate = m_energyRate;
    state.voltage = m_voltage;
    state.chargeCycles = m_chargeCycles;
    state.vendor = m_vendor;
    state.model = m_model;
    auto *watcher = new QFutureWatcher<State>(this);
    connect(watcher, &QFutureWatcher<State>::finished, this, [this, watcher]() {
        const State result = watcher->result();
        watcher->deleteLater();
        m_refreshRunning = false;
        m_available = result.available;
        m_hasBattery = result.hasBattery;
        m_percentage = result.percentage;
        m_state = result.state;
        m_charging = result.charging;
        m_pluggedIn = result.pluggedIn;
        m_onBattery = result.onBattery;
        m_timeToEmpty = result.timeToEmpty;
        m_timeToFull = result.timeToFull;
        m_health = result.health;
        m_capacityLevel = result.capacityLevel;
        m_technology = result.technology;
        m_energy = result.energy;
        m_energyFull = result.energyFull;
        m_energyFullDesign = result.energyFullDesign;
        m_energyRate = result.energyRate;
        m_voltage = result.voltage;
        m_chargeCycles = result.chargeCycles;
        m_vendor = result.vendor;
        m_model = result.model;
        const bool historyWasChanged = result.sampleHistory && addHistorySample(QDateTime::currentSecsSinceEpoch());
        if (result.notify)
            Q_EMIT dataChanged();
        if (historyWasChanged)
            Q_EMIT historyChanged();
        if (m_refreshPending)
        {
            m_refreshPending = false;
            refresh();
        }
    });
    watcher->setFuture(QtConcurrent::run([state]() { return readState(state); }));
}

BatteryController::State BatteryController::readState(State state)
{
    const QDBusConnection connection = QDBusConnection::systemBus();
    const QString upowerService = QStringLiteral("org.freedesktop.UPower");
    const QString upowerPath = QStringLiteral("/org/freedesktop/UPower");
    const QString upowerInterface = QStringLiteral("org.freedesktop.UPower");

    QDBusInterface upower(upowerService,
                          upowerPath,
                          upowerInterface,
                          connection);

    if (!upower.isValid()) {
        const bool changed = state.available || state.hasBattery;
        state.available = false;
        state.hasBattery = false;
        state.notify = changed;
        return state;
    }

    QString batteryPath;
    bool mainsOnline = false;
    const bool systemBatteryAvailable = MauiKitSystem::batteryPowerSupplyState(&batteryPath, &mainsOnline);
    batteryPath = preferredBatteryPath(batteryPath);

    QString capacityText;
    QString statusText;
    if (systemBatteryAvailable)
        MauiKitSystem::readBatteryCharge(batteryPath, &capacityText, &statusText);

    const QString normalizedStatus = statusText.trimmed().toLower();
    const bool statusImpliesAc = normalizedStatus == QLatin1String("charging")
        || normalizedStatus == QLatin1String("full")
        || normalizedStatus == QLatin1String("not charging");

    state.onBattery = !(mainsOnline || statusImpliesAc);

    const QDBusReply<QDBusObjectPath> displayDevice = upower.call(QStringLiteral("GetDisplayDevice"));
    if (!displayDevice.isValid() || displayDevice.value().path() == QLatin1String("/")) {
        const bool changed = state.available || state.hasBattery;
        state.available = true;
        state.hasBattery = false;
        state.notify = changed;
        return state;
    }

    const QString devicePath = displayDevice.value().path();
    const QString deviceInterface = QStringLiteral("org.freedesktop.UPower.Device");
    QString detailPath = devicePath;
    QStringList detailCandidates;

    const QDBusReply<QList<QDBusObjectPath>> devices = upower.call(QStringLiteral("EnumerateDevices"));
    if (devices.isValid()) {
        for (const QDBusObjectPath &candidatePath : devices.value()) {
            const QString candidate = candidatePath.path();
            QDBusInterface candidateDevice(upowerService, candidate, deviceInterface, connection);
            if (!candidateDevice.isValid())
                continue;

            const bool candidateIsBattery = dbusProperty(upowerService, candidate, deviceInterface, "Type", connection).toInt() == 2;
            const bool candidateIsPresent = dbusProperty(upowerService, candidate, deviceInterface, "IsPresent", connection).toBool();
            const bool candidatePowersSystem = dbusProperty(upowerService, candidate, deviceInterface, "PowerSupply", connection).toBool();
            if (candidateIsBattery && candidateIsPresent && candidatePowersSystem)
                detailCandidates.append(candidate);
        }
    }

    const QStringList preferredNames {QStringLiteral("BAT0"), QStringLiteral("BAT1")};
    for (const QString &preferredName : preferredNames) {
        for (const QString &candidate : detailCandidates) {
            const QString nativePath = dbusProperty(upowerService,
                                                     candidate,
                                                     deviceInterface,
                                                     "NativePath",
                                                     connection).toString();
            if (nativePath == preferredName || nativePath.endsWith(QLatin1Char('/') + preferredName)) {
                detailPath = candidate;
                break;
            }
        }

        if (detailPath != devicePath)
            break;
    }

    if (detailPath == devicePath && !detailCandidates.isEmpty())
        detailPath = detailCandidates.constFirst();

    QDBusInterface device(upowerService, devicePath, deviceInterface, connection);
    if (!device.isValid()) {
        const bool changed = state.available || state.hasBattery;
        state.available = true;
        state.hasBattery = false;
        state.notify = changed;
        return state;
    }

    const auto property = [&devicePath, &deviceInterface, &upowerService, &connection](const char *name) {
        return dbusProperty(upowerService, devicePath, deviceInterface, name, connection);
    };
    const auto detailProperty = [&detailPath, &deviceInterface, &upowerService, &connection](const char *name) {
        return dbusProperty(upowerService, detailPath, deviceInterface, name, connection);
    };

    const QVariant type = property("Type");
    const QVariant present = property("IsPresent");
    const bool hasBattery = systemBatteryAvailable && type.toInt() == 2 && present.toBool();

    state.available = true;
    state.hasBattery = hasBattery;
    if (!hasBattery) {
        state.notify = true;
        return state;
    }

    state.percentage = MauiKitSystem::parseBatteryPercent(capacityText);
    state.pluggedIn = !state.onBattery;

    double health = detailProperty("Capacity").toDouble();
    if (health <= 0.0)
        health = property("Capacity").toDouble();

    state.energy = qMax(0.0, property("Energy").toDouble());
    state.energyFull = qMax(0.0, property("EnergyFull").toDouble());
    state.energyFullDesign = qMax(0.0, detailProperty("EnergyFullDesign").toDouble());
    if (health <= 0.0 && state.energyFullDesign > 0.0) {
        const double detailEnergyFull = detailProperty("EnergyFull").toDouble();
        if (detailEnergyFull > 0.0)
            health = (detailEnergyFull / state.energyFullDesign) * 100.0;
    }
    state.health = qBound(0, qRound(health), 100);
    state.capacityLevel = capacityLevelText(detailProperty("CapacityLevel").toInt());
    state.technology = technologyText(detailProperty("Technology").toInt());
    state.energyRate = qMax(0.0, property("EnergyRate").toDouble());
    state.voltage = qMax(0.0, detailProperty("Voltage").toDouble());
    if (state.voltage <= 0.0)
        state.voltage = qMax(0.0, property("Voltage").toDouble());

    const QVariant chargeCycles = detailProperty("ChargeCycles");
    state.chargeCycles = chargeCycles.isValid() && !chargeCycles.isNull()
        ? chargeCycles.toInt()
        : -1;
    if (state.chargeCycles <= 0)
        state.chargeCycles = -1;

    state.vendor = detailProperty("Vendor").toString();
    if (state.vendor.isEmpty())
        state.vendor = property("Vendor").toString();
    state.model = detailProperty("Model").toString();
    if (state.model.isEmpty())
        state.model = property("Model").toString();

    const int stateValue = property("State").toInt();
    state.charging = normalizedStatus == QLatin1String("charging") || stateValue == 1;
    switch (stateValue) {
    case 1:
        state.state = QStringLiteral("Charging");
        break;
    case 2:
        state.state = QStringLiteral("Discharging");
        break;
    case 4:
        state.state = QStringLiteral("Fully charged");
        break;
    case 3:
        state.state = QStringLiteral("Empty");
        break;
    default:
        state.state = QStringLiteral("Unknown");
        break;
    }

    state.timeToEmpty = qMax<qint64>(0, property("TimeToEmpty").toLongLong());
    state.timeToFull = qMax<qint64>(0, property("TimeToFull").toLongLong());

    state.notify = true;
    state.sampleHistory = true;
    return state;
}

void BatteryController::loadHistory()
{
    QFile file(m_historyPath);
    if (!file.open(QIODevice::ReadOnly))
        return;

    const QJsonDocument document = QJsonDocument::fromJson(file.readAll());
    if (!document.isArray())
        return;

    for (const QJsonValue &value : document.array()) {
        const QJsonObject object = value.toObject();
        HistoryEntry entry;
        entry.timestamp = object.value(QStringLiteral("timestamp")).toVariant().toLongLong();
        entry.percentage = qBound(0, object.value(QStringLiteral("percentage")).toInt(), 100);
        entry.charging = object.value(QStringLiteral("charging")).toBool();
        entry.dischargeRate = qMax(0.0, object.value(QStringLiteral("dischargeRate")).toDouble());
        if (entry.timestamp > 0)
            m_history.append(entry);
    }

    pruneHistory(QDateTime::currentSecsSinceEpoch());
}

void BatteryController::saveHistory() const
{
    const QFileInfo fileInfo(m_historyPath);
    QDir().mkpath(fileInfo.path());

    QJsonArray array;
    for (const HistoryEntry &entry : m_history) {
        QJsonObject object;
        object.insert(QStringLiteral("timestamp"), entry.timestamp);
        object.insert(QStringLiteral("percentage"), entry.percentage);
        object.insert(QStringLiteral("charging"), entry.charging);
        object.insert(QStringLiteral("dischargeRate"), entry.dischargeRate);
        array.append(object);
    }

    QFile file(m_historyPath);
    if (file.open(QIODevice::WriteOnly | QIODevice::Truncate))
        file.write(QJsonDocument(array).toJson(QJsonDocument::Compact));
}

void BatteryController::pruneHistory(qint64 now)
{
    const qint64 oldest = now - historyLifetime;
    while (!m_history.isEmpty() && m_history.constFirst().timestamp < oldest)
        m_history.removeFirst();
}

bool BatteryController::addHistorySample(qint64 now)
{
    pruneHistory(now);

    if (!m_history.isEmpty()) {
        const HistoryEntry &last = m_history.constLast();
        const double dischargeRate = m_charging ? 0.0 : m_energyRate;
        if (now - last.timestamp < minimumSampleInterval && last.percentage == m_percentage
            && last.charging == m_charging
            && qAbs(last.dischargeRate - dischargeRate) < 0.1)
            return false;
    }

    m_history.append({now, m_percentage, m_charging, m_charging ? 0.0 : m_energyRate});
    saveHistory();
    return true;
}

QVariantList BatteryController::historyVariantList() const
{
    QVariantList result;
    result.reserve(m_history.size());
    for (const HistoryEntry &entry : m_history) {
        result.append(QVariantMap {
            {QStringLiteral("timestamp"), entry.timestamp * 1000},
            {QStringLiteral("percentage"), entry.percentage},
            {QStringLiteral("charging"), entry.charging},
            {QStringLiteral("dischargeRate"), entry.dischargeRate}
        });
    }
    return result;
}
