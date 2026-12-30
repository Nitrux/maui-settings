#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>

class QNetworkAccessManager;

class SystemManager : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool pinEnabled MEMBER m_pinEnabled NOTIFY pinEnabledChanged)
    Q_PROPERTY(QString timezone READ timezone NOTIFY timezoneChanged)
    Q_PROPERTY(QStringList timezones READ timezones NOTIFY timezonesChanged)
    Q_PROPERTY(QString locale READ locale NOTIFY localeChanged)
    Q_PROPERTY(QString hostName READ hostName NOTIFY hostNameChanged)
    Q_PROPERTY(QVariantList users READ users NOTIFY usersChanged)
    Q_PROPERTY(QStringList locales READ locales NOTIFY localesChanged)
    Q_PROPERTY(bool automaticLocation READ automaticLocation WRITE setAutomaticLocation NOTIFY automaticLocationChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(QString errorMessage READ errorMessage NOTIFY errorMessageChanged)

public:
    explicit SystemManager(QObject *parent = nullptr);

    ~SystemManager() override;
    Q_INVOKABLE void removeFingerprint(const QString &finger);
    Q_INVOKABLE void enrollFingerprint(const QString &finger);
    Q_INVOKABLE void cancelFingerprintEnrollment();

    QString timezone() const;
    QStringList timezones() const;
    QString locale() const;
    QString hostName() const;
    QVariantList users() const;
    QStringList locales() const;
    Q_INVOKABLE QString localeLabel(const QString &name) const;
    bool automaticLocation() const;
    bool busy() const;
    QString errorMessage() const;

    void setAutomaticLocation(bool enabled);

    Q_INVOKABLE void initialize();
    Q_INVOKABLE void loadTrashLocations();
    Q_INVOKABLE bool setTrashLimit(const QString &path, double percent, bool enabled = true);

    Q_INVOKABLE void setTimezone(const QString &timezone);
    Q_INVOKABLE void setLocale(const QString &locale);
    Q_INVOKABLE void setHostName(const QString &hostName);
    Q_INVOKABLE void reloadUsers();
    Q_INVOKABLE int passwordScore(const QString &password, const QString &username) const;
    Q_INVOKABLE void refreshFingerprints();
    Q_INVOKABLE QString credentialUser() const;
    Q_INVOKABLE bool credentialToolAvailable(const QString &operation) const;
    Q_INVOKABLE void manageCredential(const QString &operation, const QString &currentPin,
                                      const QString &newPin);

    Q_INVOKABLE void addUser(const QString &username, const QString &fullName, const QString &password, bool administrator, bool usePasswordQuality, const QString &avatarPath);
    Q_INVOKABLE void updateUser(const QString &username, const QString &password, const QString &avatarPath);
    Q_INVOKABLE void updateProfile(const QString &username, const QString &name, const QString &email, const QString &groups, bool groupsChanged, const QString &avatar);
    Q_INVOKABLE void deleteUser(const QString &username);
    Q_INVOKABLE void setDateTime(const QString &isoDateTime);
    Q_INVOKABLE void lookupTimezoneByLocation();

Q_SIGNALS:
    void trashLocationsLoaded(const QVariantList &locations);
    void timezoneChanged();
    void timezonesChanged();
    void localeChanged();
    void localesChanged();
    void hostNameChanged();
    void usersChanged();
    void fingerprintReaderChanged(bool available);
    void fingerprintsListed(const QStringList &fingers, bool available);
    void enrollmentReady(const QString &scanType, int stages);
    void enrollmentScanAccepted();
    void enrollmentFeedback(const QString &message);
    void enrollmentFinished(bool success, const QString &message);
    void pinEnabledChanged();
    void pinOperationSucceeded();
    void credentialMessage(const QString &message);
    void automaticLocationChanged();
    void busyChanged();
    void errorMessageChanged();
    void operationSucceeded(const QString &message);

private Q_SLOTS:
    void handleEnrollStatus(const QString &result, bool done);

private:
    QString m_readerPath;
    QString m_enrollmentPath;
    QString m_enrollmentConnection;
    void execute(const QVariantMap &arguments, const QString &successMessage);
    bool m_pinEnabled = false;
    void setBusy(bool busy);
    void setErrorMessage(const QString &message);

    QString m_timezone;
    QStringList m_timezones;
    QString m_locale;
    QString m_hostName;
    QVariantList m_users;
    QStringList m_locales;
    bool m_automaticLocation = false;
    bool m_busy = false;
    QString m_errorMessage;
    QNetworkAccessManager *m_network = nullptr;
    bool m_initialized = false;
};
