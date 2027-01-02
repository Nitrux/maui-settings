#include "bluetoothcontroller.h"

#include <BluezQt/Agent>
#include <BluezQt/Adapter>
#include <BluezQt/Battery>
#include <BluezQt/Device>
#include <BluezQt/InitManagerJob>
#include <BluezQt/Manager>
#include <BluezQt/PendingCall>

#include <algorithm>
#include <functional>
#include <utility>

#include <QDBusConnection>
#include <QDBusObjectPath>
#include <QHash>
#include <QPointer>
#include <QRandomGenerator>
#include <QTimer>
#include <QUuid>

namespace
{
struct BluetoothEntry {
    QString name;
    QString address;
    QString iconName;
    bool paired = false;
    bool connected = false;
    bool trusted = false;
    int signalStrength = 0;
    int batteryPercentage = -1;
    QString devicePath;
};
}

class PairingAgent : public BluezQt::Agent
{
public:
    using PromptHandler = std::function<void(const QString &,
                                             const QString &,
                                             const QString &,
                                             const QString &,
                                             const QString &,
                                             bool)>;

    explicit PairingAgent(PromptHandler handler, QObject *parent = nullptr)
        : BluezQt::Agent(parent)
        , m_handler(std::move(handler))
    {
    }

    QDBusObjectPath objectPath() const override
    {
        return QDBusObjectPath(QStringLiteral("/org/maui/settings/agent"));
    }

    void requestPinCode(BluezQt::DevicePtr device, const BluezQt::Request<QString> &request) override
    {
        const QString pin = randomCode();
        request.accept(pin);
        showInformationalPrompt(device, pin);
    }

    void displayPinCode(BluezQt::DevicePtr device, const QString &pinCode) override
    {
        showInformationalPrompt(device, pinCode);
    }

    void requestPasskey(BluezQt::DevicePtr device, const BluezQt::Request<quint32> &request) override
    {
        const QString passkey = randomCode();
        request.accept(passkey.toUInt());
        showInformationalPrompt(device, passkey);
    }

    void displayPasskey(BluezQt::DevicePtr device, const QString &passkey, const QString &entered) override
    {
        Q_UNUSED(entered)
        showInformationalPrompt(device, passkey);
    }

    void requestConfirmation(BluezQt::DevicePtr device,
                             const QString &passkey,
                             const BluezQt::Request<> &request) override
    {
        beginRequest(device, passkey, {}, request);
    }

    void requestAuthorization(BluezQt::DevicePtr device, const BluezQt::Request<> &request) override
    {
        beginRequest(device, {}, {}, request);
    }

    void authorizeService(BluezQt::DevicePtr device,
                          const QString &uuid,
                          const BluezQt::Request<> &request) override
    {
        if (device && device->isTrusted()) {
            request.accept();
            return;
        }
        beginRequest(device, {}, uuid, request);
    }

    void cancel() override
    {
        if (m_requestPending) {
            m_request.cancel();
            clearPendingRequest();
        }
        clearPrompt();
    }

    bool respond(const QString &requestId, bool accepted)
    {
        if (!m_requestPending || requestId.isEmpty() || requestId != m_requestId)
            return false;

        accepted ? m_request.accept() : m_request.reject();
        clearPendingRequest();
        clearPrompt();
        return true;
    }

    void dismissPrompt()
    {
        if (m_requestPending) {
            m_request.reject();
            clearPendingRequest();
        }
        clearPrompt();
    }

    void finishPairing()
    {
        // Service authorization may already be waiting for a separate reply.
        if (!m_requestPending)
            clearPrompt();
    }

private:
    static QString randomCode()
    {
        return QStringLiteral("%1").arg(QRandomGenerator::global()->bounded(1000000), 6, 10, QLatin1Char('0'));
    }

    void beginRequest(BluezQt::DevicePtr device,
                      const QString &code,
                      const QString &serviceUuid,
                      const BluezQt::Request<> &request)
    {
        if (m_requestPending) {
            request.reject();
            return;
        }

        m_request = request;
        m_requestPending = true;
        m_requestId = QUuid::createUuid().toString(QUuid::WithoutBraces);
        m_handler(deviceName(device),
                  device ? device->address() : QString(),
                  code,
                  serviceUuid,
                  m_requestId,
                  true);
    }

    void showInformationalPrompt(BluezQt::DevicePtr device, const QString &code)
    {
        if (m_requestPending)
            return;

        m_handler(deviceName(device),
                  device ? device->address() : QString(),
                  code,
                  {},
                  {},
                  false);
    }

    static QString deviceName(const BluezQt::DevicePtr &device)
    {
        if (!device)
            return {};
        return device->name().isEmpty() ? device->address() : device->name();
    }

    void clearPendingRequest()
    {
        m_requestPending = false;
        m_requestId.clear();
    }

    void clearPrompt()
    {
        m_handler({}, {}, {}, {}, {}, false);
    }

    PromptHandler m_handler;
    BluezQt::Request<> m_request;
    bool m_requestPending = false;
    QString m_requestId;
};

class BluetoothController::Private
{
public:
    explicit Private(BluetoothController *parent)
        : manager(new BluezQt::Manager(parent))
    {
    }

    BluezQt::Manager *manager;
    PairingAgent *agent = nullptr;
    BluezQt::AdapterPtr scanAdapter;
    QPointer<BluezQt::PendingCall> scanCall;
    QList<BluetoothEntry> entries;
    int pairedDeviceCount = 0;
    int availableDeviceCount = 0;
    bool initialized = false;
    bool changingDiscoverability = false;
    bool agentRegistrationRequested = false;
    QString errorMessage;
    QString pairingDeviceName;
    QString pairingDeviceAddress;
    QString pairingCode;
    QString pairingServiceUuid;
    QString pairingRequestId;
    bool pairingPromptActive = false;
    bool pairingConfirmationRequired = false;
    QHash<QString, QTimer *> notificationPairings;
    QTimer *rebuildTimer = nullptr;
};

BluetoothController::BluetoothController(QObject *parent)
    : QAbstractListModel(parent)
    , d(new Private(this))
{
    QDBusConnection::sessionBus().connect({}, QStringLiteral("/org/mauikit/system/bluetooth/pairingagent"),
                                          QStringLiteral("org.mauikit.system.bluetooth.PairingAgent"),
                                          QStringLiteral("PairingChanged"), this, SLOT(notificationPairingChanged(QString,bool)));

    d->rebuildTimer = new QTimer(this);
    d->rebuildTimer->setSingleShot(true);
    d->rebuildTimer->setInterval(250);
    connect(d->rebuildTimer, &QTimer::timeout, this, &BluetoothController::rebuild);

    d->agent = new PairingAgent([this](const QString &deviceName,
                                      const QString &deviceAddress,
                                      const QString &code,
                                      const QString &serviceUuid,
                                      const QString &requestId,
                                      bool confirmationRequired) {
        setPairingPrompt(deviceName,
                         deviceAddress,
                         code,
                         serviceUuid,
                         requestId,
                         confirmationRequired);
    }, this);

    connect(d->manager, &BluezQt::Manager::operationalChanged, this, [this] {
        if (d->manager->isOperational() && !d->agentRegistrationRequested) {
            d->agentRegistrationRequested = true;
            watchCall(d->manager->registerAgent(d->agent));
        } else if (!d->manager->isOperational()) {
            d->agentRegistrationRequested = false;
            d->scanAdapter.clear();
            d->scanCall.clear();
            Q_EMIT discoveringChanged();
        }
        Q_EMIT discoverableChanged();
        Q_EMIT availableChanged();
        rebuild();
    });
    connect(d->manager, &BluezQt::Manager::adapterAdded, this, [this] {
        Q_EMIT discoverableChanged();
        Q_EMIT availableChanged();
        Q_EMIT poweredChanged();
        Q_EMIT adapterNameChanged();
        rebuild();
    });
    connect(d->manager, &BluezQt::Manager::adapterRemoved, this, [this](BluezQt::AdapterPtr adapter) {
        if (d->scanAdapter == adapter) {
            d->scanAdapter.clear();
            d->scanCall.clear();
            Q_EMIT discoveringChanged();
        }
        Q_EMIT discoverableChanged();
        Q_EMIT availableChanged();
        Q_EMIT poweredChanged();
        Q_EMIT adapterNameChanged();
        rebuild();
    });
    connect(d->manager, &BluezQt::Manager::adapterChanged, this, [this](BluezQt::AdapterPtr adapter) {
        if (d->scanAdapter == adapter && !adapter->isPowered()) {
            d->scanAdapter.clear();
            d->scanCall.clear();
        }
        Q_EMIT poweredChanged();
        Q_EMIT discoveringChanged();
        Q_EMIT discoverableChanged();
        Q_EMIT adapterNameChanged();
        rebuild();
    });
    connect(d->manager, &BluezQt::Manager::deviceAdded, this, [this](BluezQt::DevicePtr device) {
        if (device) {
            const auto watchBattery = [this](const BluezQt::BatteryPtr &battery) {
                if (!battery)
                    return;

                connect(battery.data(), &BluezQt::Battery::percentageChanged, this, [this] {
                    scheduleRebuild();
                });
            };
            connect(device.data(), &BluezQt::Device::batteryChanged, this,
                    [this, watchBattery](BluezQt::BatteryPtr battery) {
                watchBattery(battery);
                scheduleRebuild();
            });
            watchBattery(device->battery());
        }
        scheduleRebuild();
    });
    connect(d->manager, &BluezQt::Manager::deviceRemoved, this, [this](BluezQt::DevicePtr device) {
        if (device)
            notificationPairingChanged(device->ubi(), false);
        scheduleRebuild();
    });
    connect(d->manager, &BluezQt::Manager::deviceChanged, this, [this] {
        scheduleRebuild();
    });

    auto *job = d->manager->init();
    connect(job, &BluezQt::InitManagerJob::result, this, [this](BluezQt::InitManagerJob *finishedJob) {
        d->initialized = true;
        if (finishedJob->error()) {
            setErrorMessage(finishedJob->errorText());
        } else if (d->manager->isOperational() && !d->agentRegistrationRequested) {
            d->agentRegistrationRequested = true;
            watchCall(d->manager->registerAgent(d->agent));
        }
        Q_EMIT discoverableChanged();
        Q_EMIT availableChanged();
        Q_EMIT poweredChanged();
        Q_EMIT discoveringChanged();
        Q_EMIT adapterNameChanged();
        rebuild();
    });
    job->start();
}

BluetoothController::~BluetoothController()
{
    delete d;
}

int BluetoothController::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : d->entries.size();
}

QVariant BluetoothController::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= d->entries.size()) {
        return {};
    }

    const auto &entry = d->entries.at(index.row());
    switch (role) {
    case Qt::DisplayRole:
    case NameRole:
        return entry.name;
    case AddressRole:
        return entry.address;
    case IconNameRole:
        return entry.iconName;
    case PairedRole:
        return entry.paired;
    case ConnectedRole:
        return entry.connected;
    case TrustedRole:
        return entry.trusted;
    case SignalStrengthRole:
        return entry.signalStrength;
    case BatteryPercentageRole:
        return entry.batteryPercentage;
    case DevicePathRole:
        return entry.devicePath;
    default:
        return {};
    }
}

QHash<int, QByteArray> BluetoothController::roleNames() const
{
    return {
        {NameRole, "name"},
        {AddressRole, "address"},
        {IconNameRole, "iconName"},
        {PairedRole, "paired"},
        {ConnectedRole, "connected"},
        {TrustedRole, "trusted"},
        {SignalStrengthRole, "signalStrength"},
        {BatteryPercentageRole, "batteryPercentage"},
        {DevicePathRole, "devicePath"},
    };
}

bool BluetoothController::available() const
{
    return d->initialized && d->manager->isOperational() && !d->manager->adapters().isEmpty();
}

bool BluetoothController::powered() const
{
    for (const auto &adapter : d->manager->adapters()) {
        if (adapter->isPowered()) {
            return true;
        }
    }
    return false;
}

void BluetoothController::setPowered(bool powered)
{
    clearError();
    if (powered) {
        d->manager->setBluetoothBlocked(false);
    } else {
        stopDiscovery();
    }

    for (const auto &adapter : d->manager->adapters()) {
        watchCall(adapter->setPowered(powered));
    }
}

bool BluetoothController::discovering() const
{
    return bool(d->scanAdapter);
}

bool BluetoothController::discoverable() const
{
    const auto adapter = d->manager->usableAdapter();
    return adapter && adapter->isDiscoverable();
}

bool BluetoothController::changingDiscoverability() const
{
    return d->changingDiscoverability;
}

void BluetoothController::setDiscoverable(bool enabled)
{
    const auto adapter = d->manager->usableAdapter();
    if (!adapter || d->changingDiscoverability)
        return;

    clearError();
    d->changingDiscoverability = true;
    Q_EMIT discoverableChanged();

    const auto finish = [this](BluezQt::PendingCall *) {
        d->changingDiscoverability = false;
        Q_EMIT discoverableChanged();
    };
    const auto apply = [this, adapter, enabled, finish] {
        auto *call = adapter->setDiscoverable(enabled);
        connect(call, &BluezQt::PendingCall::finished, this, finish);
        watchCall(call);
    };
    if (!enabled) {
        apply();
        return;
    }

    const auto then = [this, finish](BluezQt::PendingCall *call, auto next) {
        connect(call, &BluezQt::PendingCall::finished, this, [next, finish](BluezQt::PendingCall *result) {
            if (result->error())
                finish(result);
            else
                next();
        });
        watchCall(call);
    };
    then(adapter->setDiscoverableTimeout(120), [adapter, then, apply] {
        if (adapter->isPairable()) {
            apply();
            return;
        }
        then(adapter->setPairableTimeout(120), [adapter, then, apply] {
            then(adapter->setPairable(true), apply);
        });
    });
}

QString BluetoothController::adapterName() const
{
    const auto adapter = d->manager->usableAdapter();
    if (adapter) {
        return adapter->name();
    }
    const auto adapters = d->manager->adapters();
    return adapters.isEmpty() ? QString() : adapters.constFirst()->name();
}

int BluetoothController::pairedDeviceCount() const
{
    return d->pairedDeviceCount;
}

int BluetoothController::availableDeviceCount() const
{
    return d->availableDeviceCount;
}

QString BluetoothController::errorMessage() const
{
    return d->errorMessage;
}

bool BluetoothController::pairingPromptActive() const
{
    return d->pairingPromptActive;
}

bool BluetoothController::pairingConfirmationRequired() const
{
    return d->pairingConfirmationRequired;
}

QString BluetoothController::pairingDeviceName() const
{
    return d->pairingDeviceName;
}

QString BluetoothController::pairingDeviceAddress() const
{
    return d->pairingDeviceAddress;
}

QString BluetoothController::pairingCode() const
{
    return d->pairingCode;
}

QString BluetoothController::pairingServiceUuid() const
{
    return d->pairingServiceUuid;
}

QString BluetoothController::pairingRequestId() const
{
    return d->pairingRequestId;
}

void BluetoothController::setDiscoveryEnabled(bool enabled)
{
    if (!enabled) {
        stopDiscovery();
        return;
    }
    if (d->scanAdapter || d->scanCall)
        return;

    clearError();
    const auto adapter = d->manager->usableAdapter();
    if (!adapter) {
        setErrorMessage(tr("Turn on a Bluetooth adapter before scanning."));
        return;
    }
    d->scanAdapter = adapter;
    d->scanCall = adapter->startDiscovery();
    connect(d->scanCall, &BluezQt::PendingCall::finished, this, [this](BluezQt::PendingCall *call) {
        if (d->scanCall != call)
            return;
        d->scanCall.clear();
        if (call->error())
            d->scanAdapter.clear();
    });
    watchCall(d->scanCall);
    Q_EMIT discoveringChanged();
}

void BluetoothController::stopDiscovery(std::function<void()> next, std::function<void()> failed)
{
    // BlueZ rejects StopDiscovery while StartDiscovery is still pending.
    if (d->scanCall) {
        connect(d->scanCall, &BluezQt::PendingCall::finished, this, [this, next, failed](BluezQt::PendingCall *call) {
            if (!call->error() || !d->scanAdapter)
                stopDiscovery(next, failed);
            else if (failed)
                failed();
        });
        return;
    }
    if (!d->scanAdapter) {
        if (next)
            next();
        return;
    }
    d->scanCall = d->scanAdapter->stopDiscovery();
    connect(d->scanCall, &BluezQt::PendingCall::finished, this, [this, next, failed](BluezQt::PendingCall *call) {
        if (d->scanCall != call) {
            if (failed)
                failed();
            return;
        }
        d->scanCall.clear();
        if (call->error()) {
            if (failed)
                failed();
            return;
        }
        d->scanAdapter.clear();
        if (next)
            next();
    });
    watchCall(d->scanCall);
}

void BluetoothController::setAdapterName(const QString &name)
{
    clearError();
    const auto adapter = d->manager->usableAdapter();
    if (!adapter) {
        setErrorMessage(tr("The Bluetooth adapter is no longer available."));
        return;
    }

    const QString trimmedName = name.trimmed();
    if (trimmedName.isEmpty()) {
        setErrorMessage(tr("Enter a name for this Bluetooth device."));
        return;
    }
    if (trimmedName == adapter->name()) {
        return;
    }
    watchCall(adapter->setName(trimmedName));
}

void BluetoothController::notificationPairingChanged(const QString &devicePath, bool active)
{
    if (auto *timer = d->notificationPairings.take(devicePath)) {
        timer->stop();
        timer->deleteLater();
        if (!active)
            Q_EMIT pairingFinished(devicePath, false, {});
    }
    if (!active)
        return;

    auto *timer = new QTimer(this);
    timer->setSingleShot(true);
    connect(timer, &QTimer::timeout, this, [this, devicePath] {
        notificationPairingChanged(devicePath, false);
    });
    d->notificationPairings.insert(devicePath, timer);
    timer->start(120000);
    Q_EMIT notificationPairingStarted(devicePath);
    scheduleRebuild();
}

void BluetoothController::pairDevice(const QString &devicePath)
{
    clearError();
    const auto failed = [this, devicePath] {
        Q_EMIT pairingFinished(devicePath, false, {});
    };
    stopDiscovery([this, devicePath, failed] {
        const auto device = d->manager->deviceForUbi(devicePath);
        if (!device) {
            failed();
            setErrorMessage(tr("The Bluetooth device is no longer available."));
            return;
        }
        auto *call = device->pair();
        connect(call, &BluezQt::PendingCall::finished, this, [this, device, devicePath](BluezQt::PendingCall *pair) {
            d->agent->finishPairing();
            Q_EMIT pairingFinished(devicePath, !pair->error(), device->name().isEmpty() ? device->address() : device->name());
            if (pair->error())
                return;

            auto *trust = device->setTrusted(true);
            connect(trust, &BluezQt::PendingCall::finished, this, [this, device](BluezQt::PendingCall *result) {
                if (!result->error())
                    watchCall(device->connectToDevice());
            });
            watchCall(trust);
        });
        watchCall(call);
    }, failed);
}

void BluetoothController::unpairDevice(const QString &devicePath)
{
    clearError();
    const auto device = d->manager->deviceForUbi(devicePath);
    if (!device || !device->adapter()) {
        setErrorMessage(tr("The Bluetooth device is no longer available."));
        return;
    }
    watchCall(device->adapter()->removeDevice(device));
}

void BluetoothController::connectDevice(const QString &devicePath)
{
    clearError();
    stopDiscovery([this, devicePath] {
        const auto device = d->manager->deviceForUbi(devicePath);
        if (!device) {
            setErrorMessage(tr("The Bluetooth device is no longer available."));
            return;
        }
        watchCall(device->connectToDevice());
    });
}

void BluetoothController::disconnectDevice(const QString &devicePath)
{
    clearError();
    const auto device = d->manager->deviceForUbi(devicePath);
    if (!device) {
        setErrorMessage(tr("The Bluetooth device is no longer available."));
        return;
    }
    watchCall(device->disconnectFromDevice());
}

void BluetoothController::updateDevice(const QString &devicePath,
                                       const QString &name,
                                       bool trusted)
{
    clearError();
    const auto device = d->manager->deviceForUbi(devicePath);
    if (!device) {
        setErrorMessage(tr("The Bluetooth device is no longer available."));
        return;
    }

    const QString trimmedName = name.trimmed();
    if (!trimmedName.isEmpty() && trimmedName != device->name()) {
        watchCall(device->setName(trimmedName));
    }
    if (trusted != device->isTrusted()) {
        watchCall(device->setTrusted(trusted));
    }
}

void BluetoothController::respondToPairingPrompt(const QString &requestId, bool accepted)
{
    if (!d->agent->respond(requestId, accepted))
        setErrorMessage(tr("The Bluetooth authorization request is no longer active."));
}

void BluetoothController::dismissPairingPrompt()
{
    d->agent->dismissPrompt();
}

void BluetoothController::clearError()
{
    setErrorMessage({});
}

void BluetoothController::rebuild()
{
    QList<BluetoothEntry> entries;
    for (const auto &device : d->manager->devices()) {
        if (!device || device->remoteName().isEmpty()) {
            continue;
        }

        BluetoothEntry entry;
        entry.name = device->name().isEmpty() ? device->address() : device->name();
        entry.address = device->address();
        entry.iconName = device->icon();
        entry.paired = device->isPaired();
        entry.connected = device->isConnected();
        entry.trusted = device->isTrusted();
        entry.signalStrength = device->rssi();
        const auto battery = device->battery();
        entry.batteryPercentage = battery ? battery->percentage() : -1;
        entry.devicePath = device->ubi();
        if (entry.paired) {
            if (auto *timer = d->notificationPairings.take(entry.devicePath)) {
                timer->stop();
                timer->deleteLater();
                Q_EMIT pairingFinished(entry.devicePath, true, entry.name);
            }
        }
        entries.append(entry);
    }

    std::sort(entries.begin(), entries.end(), [](const BluetoothEntry &left, const BluetoothEntry &right) {
        if (left.connected != right.connected) {
            return left.connected;
        }
        if (left.paired != right.paired) {
            return left.paired;
        }
        return left.signalStrength > right.signalStrength;
    });

    const auto key = [](const BluetoothEntry &entry) {
        return entry.devicePath;
    };

    for (int row = d->entries.size() - 1; row >= 0; --row) {
        const auto oldKey = key(d->entries.at(row));
        const bool stillPresent = std::any_of(entries.cbegin(), entries.cend(), [&key, &oldKey](const BluetoothEntry &entry) {
            return key(entry) == oldKey;
        });
        if (!stillPresent) {
            beginRemoveRows({}, row, row);
            d->entries.removeAt(row);
            endRemoveRows();
        }
    }

    for (int targetRow = 0; targetRow < entries.size(); ++targetRow) {
        const auto targetKey = key(entries.at(targetRow));
        int currentRow = -1;
        for (int row = targetRow; row < d->entries.size(); ++row) {
            if (key(d->entries.at(row)) == targetKey) {
                currentRow = row;
                break;
            }
        }

        if (currentRow < 0) {
            beginInsertRows({}, targetRow, targetRow);
            d->entries.insert(targetRow, entries.at(targetRow));
            endInsertRows();
        } else {
            if (currentRow != targetRow) {
                beginMoveRows({}, currentRow, currentRow, {}, targetRow);
                d->entries.move(currentRow, targetRow);
                endMoveRows();
            }
            d->entries[targetRow] = entries.at(targetRow);
            Q_EMIT dataChanged(index(targetRow, 0), index(targetRow, 0));
        }
    }

    const int pairedDeviceCount = std::count_if(entries.cbegin(), entries.cend(), [](const BluetoothEntry &entry) {
        return entry.paired;
    });
    const int availableDeviceCount = entries.size() - pairedDeviceCount;
    if (d->pairedDeviceCount != pairedDeviceCount || d->availableDeviceCount != availableDeviceCount) {
        d->pairedDeviceCount = pairedDeviceCount;
        d->availableDeviceCount = availableDeviceCount;
        Q_EMIT deviceCountsChanged();
    }
}

void BluetoothController::scheduleRebuild()
{
    d->rebuildTimer->start();
}

void BluetoothController::watchCall(QObject *object)
{
    auto *call = qobject_cast<BluezQt::PendingCall *>(object);
    if (!call) {
        return;
    }

    connect(call, &BluezQt::PendingCall::finished, this, [this](BluezQt::PendingCall *finishedCall) {
        const int error = finishedCall->error();
        if (error) {
            setErrorMessage(finishedCall->errorText());
        }
        rebuild();
        Q_EMIT poweredChanged();
        Q_EMIT discoveringChanged();
        finishedCall->deleteLater();
    });
}

void BluetoothController::setErrorMessage(const QString &message)
{
    if (d->errorMessage == message) {
        return;
    }
    d->errorMessage = message;
    Q_EMIT errorMessageChanged();
}

void BluetoothController::setPairingPrompt(const QString &deviceName,
                                           const QString &deviceAddress,
                                           const QString &code,
                                           const QString &serviceUuid,
                                           const QString &requestId,
                                           bool confirmationRequired)
{
    d->pairingDeviceName = deviceName;
    d->pairingDeviceAddress = deviceAddress;
    d->pairingCode = code;
    d->pairingServiceUuid = serviceUuid;
    d->pairingRequestId = requestId;
    d->pairingConfirmationRequired = confirmationRequired;
    d->pairingPromptActive = !deviceName.isEmpty();
    Q_EMIT pairingPromptChanged();
}
