#pragma once

#include <QObject>
#include <QTimer>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

class AboutInfo : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(QVariantMap frameworkVersions READ frameworkVersions NOTIFY informationChanged)
    Q_PROPERTY(QString osDistribution READ osDistribution NOTIFY informationChanged)
    Q_PROPERTY(QString osVersion READ osVersion NOTIFY informationChanged)
    Q_PROPERTY(QString osKernel READ osKernel NOTIFY informationChanged)
    Q_PROPERTY(QString osSession READ osSession NOTIFY informationChanged)
    Q_PROPERTY(QString hostName READ hostName NOTIFY informationChanged)
    Q_PROPERTY(QString cpuModel READ cpuModel NOTIFY informationChanged)
    Q_PROPERTY(QString cpuArchitecture READ cpuArchitecture NOTIFY informationChanged)
    Q_PROPERTY(QString memoryTotal READ memoryTotal NOTIFY informationChanged)
    Q_PROPERTY(QString memoryAvailable READ memoryAvailable NOTIFY informationChanged)
    Q_PROPERTY(QVariantList graphicsDevices READ graphicsDevices NOTIFY informationChanged)
    Q_PROPERTY(QVariantList storageDevices READ storageDevices NOTIFY storageDevicesChanged)
    Q_PROPERTY(QVariantList storageVolumes READ storageVolumes NOTIFY storageDevicesChanged)

public:
    explicit AboutInfo(QObject *parent = nullptr);

    bool active() const;
    void setActive(bool active);
    QVariantMap frameworkVersions() const;
    QString osDistribution() const;
    QString osVersion() const;
    QString osKernel() const;
    QString osSession() const;
    QString hostName() const;
    QString cpuModel() const;
    QString cpuArchitecture() const;
    QString memoryTotal() const;
    QString memoryAvailable() const;
    QVariantList graphicsDevices() const;
    QVariantList storageDevices() const;
    QVariantList storageVolumes() const;

Q_SIGNALS:
    void activeChanged();
    void informationChanged();
    void storageDevicesChanged();

private:
    void initialize();
    void refreshStorageDevices();
    static QVariantMap readInformation();
    static QVariantMap readFrameworkVersions();

private:
    static QString formatBytes(qint64 bytes);
    static QString readReleaseValue(const QString &path, const QString &key);
    static qint64 readMemInfoValueKB(const QString &key);
    static QString readCpuModel();
    static QVariantList graphicsDeviceList();

    bool m_active = false;
    bool m_initialized = false;
    bool m_storageRefreshRunning = false;
    QTimer m_storageTimer;
    QVariantMap m_information;
    QVariantList m_graphicsDevices;
    QVariantList m_storageDevices;
};
