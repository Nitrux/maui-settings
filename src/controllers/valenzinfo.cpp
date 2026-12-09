#include "valenzinfo.h"

#include <QDir>
#include <QFile>
#include <QProcess>
#include <QStandardPaths>
#include <QSettings>
#include <QStringList>
#include <QVariant>
#include <QtGlobal>

namespace
{
constexpr auto distroConfigPath = "/etc/valenz/valenz.conf";

QVariant settingValue(const QSettings &userSettings, const QSettings &distroSettings, const QString &key, const QVariant &fallback)
{
    if (userSettings.contains(key))
        return userSettings.value(key);
    if (distroSettings.contains(key))
        return distroSettings.value(key);
    return fallback;
}

QString normalizedChoice(const QString &value, const QStringList &choices, const QString &fallback)
{
    const QString normalized = value.trimmed().toLower();
    return choices.contains(normalized) ? normalized : fallback;
}
} // namespace

ValenzInfo::ValenzInfo(QObject *parent)
    : QObject(parent)
    , m_configPath(QDir::homePath() + QStringLiteral("/.config/valenz/valenz.conf"))
    , m_available(!QStandardPaths::findExecutable(QStringLiteral("valenz")).isEmpty())
{
    load();
}

bool ValenzInfo::available() const { return m_available; }
QString ValenzInfo::configPath() const { return m_configPath; }
int ValenzInfo::barHeight() const { return m_barHeight; }
int ValenzInfo::barLayerSpacingTop() const { return m_barLayerSpacingTop; }
int ValenzInfo::barLayerSpacingBottom() const { return m_barLayerSpacingBottom; }
int ValenzInfo::barLayerSpacingLeft() const { return m_barLayerSpacingLeft; }
int ValenzInfo::barLayerSpacingRight() const { return m_barLayerSpacingRight; }
QString ValenzInfo::screenPlacement() const { return m_screenPlacement; }
QString ValenzInfo::controlCenterIconMode() const { return m_controlCenterIconMode; }
QString ValenzInfo::lightColorScheme() const { return m_lightColorScheme; }
QString ValenzInfo::darkColorScheme() const { return m_darkColorScheme; }
QString ValenzInfo::controlCenterPowerCommand() const { return m_controlCenterPowerCommand; }
QString ValenzInfo::controlCenterSettingsCommand() const { return m_controlCenterSettingsCommand; }
QString ValenzInfo::launcherCommand() const { return m_launcherCommand; }
QString ValenzInfo::clipboardCommand() const { return m_clipboardCommand; }
QString ValenzInfo::controlCenterDiskUsagePath() const { return m_controlCenterDiskUsagePath; }
QString ValenzInfo::controlCenterGpuTemperatureDevice() const { return m_controlCenterGpuTemperatureDevice; }
bool ValenzInfo::controlCenterGpuAvailable() const
{
    const auto readValue = [](const QString &path) {
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
            return QString();
        return QString::fromUtf8(file.readAll()).trimmed();
    };
    const QDir drm(QStringLiteral("/sys/class/drm"));
    QStringList devices;
    for (const QString &card : drm.entryList({QStringLiteral("card*")}, QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name))
    {
        bool validCard = false;
        card.mid(4).toInt(&validCard);
        if (!validCard)
            continue;
        const QString device = drm.filePath(card + QStringLiteral("/device"));
        if (readValue(device + QStringLiteral("/boot_vga")) == QStringLiteral("1"))
            devices.prepend(device);
        else
            devices.append(device);
    }
    if (devices.isEmpty())
        return false;

    QString selectedDevice = devices.first();
    for (const QString &candidate : devices)
    {
        if (QDir(candidate).canonicalPath().section(QLatin1Char('/'), -1) == m_controlCenterGpuTemperatureDevice)
        {
            selectedDevice = candidate;
            break;
        }
    }
    if (readValue(selectedDevice + QStringLiteral("/vendor")) == QStringLiteral("0x10de"))
    {
        QProcess process;
        process.start(QStringLiteral("nvidia-smi"),
            {QStringLiteral("--id=") + QDir(selectedDevice).canonicalPath().section(QLatin1Char('/'), -1),
             QStringLiteral("--query-gpu=utilization.gpu,temperature.gpu,memory.used,memory.total"),
             QStringLiteral("--format=csv,noheader,nounits")});
        if (process.waitForFinished(1000) && process.exitStatus() == QProcess::NormalExit && process.exitCode() == 0)
        {
            const QStringList values = QString::fromUtf8(process.readAllStandardOutput()).trimmed().split(QLatin1Char(','));
            if (values.size() == 4)
            {
                bool usageOk = false;
                bool temperatureOk = false;
                bool usedOk = false;
                bool totalOk = false;
                const int usage = values.at(0).trimmed().toInt(&usageOk);
                const int temperature = values.at(1).trimmed().toInt(&temperatureOk);
                const int used = values.at(2).trimmed().toInt(&usedOk);
                const int total = values.at(3).trimmed().toInt(&totalOk);
                if ((usageOk && usage >= 0) || (temperatureOk && temperature >= 0)
                    || (usedOk && totalOk && used >= 0 && total > 0))
                    return true;
            }
        }
    }
    else
    {
        bool usageOk = false;
        const int usage = readValue(selectedDevice + QStringLiteral("/gpu_busy_percent")).toInt(&usageOk);
        if (usageOk && usage >= 0 && usage <= 100)
            return true;
        bool usedOk = false;
        bool totalOk = false;
        readValue(selectedDevice + QStringLiteral("/mem_info_vram_used")).toULongLong(&usedOk);
        const quint64 total = readValue(selectedDevice + QStringLiteral("/mem_info_vram_total")).toULongLong(&totalOk);
        if (usedOk && totalOk && total > 0)
            return true;
    }
    const QDir hwmon(selectedDevice + QStringLiteral("/hwmon"));
    for (const QString &entry : hwmon.entryList({QStringLiteral("hwmon*")}, QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name))
    {
        const QDir sensor(hwmon.filePath(entry));
        for (const QString &input : sensor.entryList({QStringLiteral("temp*_input")}, QDir::Files, QDir::Name))
        {
            bool ok = false;
            const int temperature = readValue(sensor.filePath(input)).toInt(&ok);
            if (ok && temperature >= 0)
                return true;
        }
    }
    return false;
}

bool ValenzInfo::mprisAlwaysVisible() const { return m_mprisAlwaysVisible; }
double ValenzInfo::weatherLatitude() const { return m_weatherLatitude; }
double ValenzInfo::weatherLongitude() const { return m_weatherLongitude; }
QString ValenzInfo::weatherTemperatureUnit() const { return m_weatherTemperatureUnit; }
int ValenzInfo::weatherRefreshMinutes() const { return m_weatherRefreshMinutes; }

void ValenzInfo::setChanged() { Q_EMIT settingsChanged(); }

#define SET_BOUNDED_INTEGER(Name, Member, Minimum, Maximum) \
    void ValenzInfo::set##Name(int value) \
    { \
        value = qBound(Minimum, value, Maximum); \
        if (Member == value) \
            return; \
        Member = value; \
        setChanged(); \
    }

SET_BOUNDED_INTEGER(BarHeight, m_barHeight, 1, 100)
SET_BOUNDED_INTEGER(BarLayerSpacingTop, m_barLayerSpacingTop, 0, 64)
SET_BOUNDED_INTEGER(BarLayerSpacingBottom, m_barLayerSpacingBottom, 0, 64)
SET_BOUNDED_INTEGER(BarLayerSpacingLeft, m_barLayerSpacingLeft, 0, 64)
SET_BOUNDED_INTEGER(BarLayerSpacingRight, m_barLayerSpacingRight, 0, 64)

#undef SET_BOUNDED_INTEGER

void ValenzInfo::setScreenPlacement(const QString &value)
{
    const QString normalized = normalizedChoice(value, {QStringLiteral("active"), QStringLiteral("all")}, QStringLiteral("active"));
    if (m_screenPlacement == normalized)
        return;
    m_screenPlacement = normalized;
    setChanged();
}

void ValenzInfo::setControlCenterIconMode(const QString &value)
{
    const QString normalized = normalizedChoice(value, {QStringLiteral("system16"), QStringLiteral("nerd")}, QStringLiteral("system16"));
    if (m_controlCenterIconMode == normalized)
        return;
    m_controlCenterIconMode = normalized;
    setChanged();
}

void ValenzInfo::setLightColorScheme(const QString &value)
{
    const QString normalized = value.trimmed().isEmpty() ? QStringLiteral("CatppuccinLatteNitrux") : value.trimmed();
    if (m_lightColorScheme == normalized)
        return;
    m_lightColorScheme = normalized;
    setChanged();
}

void ValenzInfo::setDarkColorScheme(const QString &value)
{
    const QString normalized = value.trimmed().isEmpty() ? QStringLiteral("CatppuccinMochaNitrux") : value.trimmed();
    if (m_darkColorScheme == normalized)
        return;
    m_darkColorScheme = normalized;
    setChanged();
}

void ValenzInfo::setControlCenterPowerCommand(const QString &value)
{
    const QString normalized = value.trimmed().isEmpty() ? QStringLiteral("qmlogout") : value.trimmed();
    if (m_controlCenterPowerCommand == normalized)
        return;
    m_controlCenterPowerCommand = normalized;
    setChanged();
}

void ValenzInfo::setControlCenterSettingsCommand(const QString &value)
{
    const QString normalized = value.trimmed().isEmpty() ? QStringLiteral("systemsettings") : value.trimmed();
    if (m_controlCenterSettingsCommand == normalized)
        return;
    m_controlCenterSettingsCommand = normalized;
    setChanged();
}

void ValenzInfo::setLauncherCommand(const QString &value)
{
    const QString normalized = value.trimmed().isEmpty() ? QStringLiteral("vicinae toggle") : value.trimmed();
    if (m_launcherCommand == normalized)
        return;
    m_launcherCommand = normalized;
    setChanged();
}

void ValenzInfo::setClipboardCommand(const QString &value)
{
    const QString normalized = value.trimmed().isEmpty() ? QStringLiteral("vicinae vicinae://launch/clipboard/history") : value.trimmed();
    if (m_clipboardCommand == normalized)
        return;
    m_clipboardCommand = normalized;
    setChanged();
}

void ValenzInfo::setControlCenterDiskUsagePath(const QString &value)
{
    QString normalized = value.trimmed();
    if (normalized.isEmpty())
        normalized = QStringLiteral("/");
    if (!normalized.startsWith(QLatin1Char('/')))
        normalized.prepend(QLatin1Char('/'));
    if (m_controlCenterDiskUsagePath == normalized)
        return;
    m_controlCenterDiskUsagePath = normalized;
    setChanged();
}

void ValenzInfo::setControlCenterGpuTemperatureDevice(const QString &value)
{
    const QString normalized = value.trimmed();
    if (m_controlCenterGpuTemperatureDevice == normalized)
        return;
    m_controlCenterGpuTemperatureDevice = normalized;
    setChanged();
}

void ValenzInfo::setMprisAlwaysVisible(bool value)
{
    if (m_mprisAlwaysVisible == value)
        return;
    m_mprisAlwaysVisible = value;
    setChanged();
}

void ValenzInfo::setWeatherLatitude(double value)
{
    value = qBound(-90.0, value, 90.0);
    if (qFuzzyCompare(m_weatherLatitude, value))
        return;
    m_weatherLatitude = value;
    setChanged();
}

void ValenzInfo::setWeatherLongitude(double value)
{
    value = qBound(-180.0, value, 180.0);
    if (qFuzzyCompare(m_weatherLongitude, value))
        return;
    m_weatherLongitude = value;
    setChanged();
}

void ValenzInfo::setWeatherTemperatureUnit(const QString &value)
{
    const QString normalized = normalizedChoice(value, {QStringLiteral("celsius"), QStringLiteral("fahrenheit")}, QStringLiteral("celsius"));
    if (m_weatherTemperatureUnit == normalized)
        return;
    m_weatherTemperatureUnit = normalized;
    setChanged();
}

void ValenzInfo::setWeatherRefreshMinutes(int value)
{
    value = qBound(5, value, 180);
    if (m_weatherRefreshMinutes == value)
        return;
    m_weatherRefreshMinutes = value;
    setChanged();
}

void ValenzInfo::reload()
{
    load();
}

void ValenzInfo::load()
{
    const QSettings userSettings(m_configPath, QSettings::IniFormat);
    const QSettings distroSettings(QString::fromLatin1(distroConfigPath), QSettings::IniFormat);
    const auto value = [&userSettings, &distroSettings](const QString &key, const QVariant &fallback)
    {
        return settingValue(userSettings, distroSettings, key, fallback);
    };

    m_barHeight = qBound(1, value(QStringLiteral("Window/barHeight"), 56).toInt(), 100);
    m_barLayerSpacingTop = qBound(0, value(QStringLiteral("Window/barLayerSpacingTop"), 0).toInt(), 64);
    m_barLayerSpacingBottom = qBound(0, value(QStringLiteral("Window/barLayerSpacingBottom"), 0).toInt(), 64);
    m_barLayerSpacingLeft = qBound(0, value(QStringLiteral("Window/barLayerSpacingLeft"), 0).toInt(), 64);
    m_barLayerSpacingRight = qBound(0, value(QStringLiteral("Window/barLayerSpacingRight"), 0).toInt(), 64);
    m_screenPlacement = normalizedChoice(value(QStringLiteral("Window/screenPlacement"), QStringLiteral("active")).toString(), {QStringLiteral("active"), QStringLiteral("all")}, QStringLiteral("active"));
    m_controlCenterIconMode = normalizedChoice(value(QStringLiteral("ControlCenter/iconMode"), QStringLiteral("system16")).toString(), {QStringLiteral("system16"), QStringLiteral("nerd")}, QStringLiteral("system16"));
    m_lightColorScheme = value(QStringLiteral("ColorScheme/lighColors"), QStringLiteral("CatppuccinLatteNitrux")).toString().trimmed();
    if (m_lightColorScheme.isEmpty()) m_lightColorScheme = QStringLiteral("CatppuccinLatteNitrux");
    m_darkColorScheme = value(QStringLiteral("ColorScheme/darkColors"), QStringLiteral("CatppuccinMochaNitrux")).toString().trimmed();
    if (m_darkColorScheme.isEmpty()) m_darkColorScheme = QStringLiteral("CatppuccinMochaNitrux");
    m_controlCenterPowerCommand = value(QStringLiteral("ControlCenter/powerCommand"), QStringLiteral("qmlogout")).toString().trimmed();
    m_controlCenterSettingsCommand = value(QStringLiteral("ControlCenter/settingsCommand"), QStringLiteral("systemsettings")).toString().trimmed();
    m_launcherCommand = value(QStringLiteral("Actions/launcherCommand"), QStringLiteral("vicinae toggle")).toString().trimmed();
    m_clipboardCommand = value(QStringLiteral("Actions/clipboardCommand"), QStringLiteral("vicinae vicinae://launch/clipboard/history")).toString().trimmed();
    m_controlCenterDiskUsagePath = value(QStringLiteral("ControlCenter/diskUsagePath"), QStringLiteral("/")).toString().trimmed();
    m_controlCenterGpuTemperatureDevice = value(QStringLiteral("ControlCenter/gpuTemperatureDevice"), QString()).toString().trimmed();
    m_mprisAlwaysVisible = value(QStringLiteral("Mpris/alwaysVisible"), false).toBool();
    m_weatherLatitude = qBound(-90.0, value(QStringLiteral("Weather/latitude"), 40.7128).toDouble(), 90.0);
    m_weatherLongitude = qBound(-180.0, value(QStringLiteral("Weather/longitude"), -74.0060).toDouble(), 180.0);
    m_weatherTemperatureUnit = normalizedChoice(value(QStringLiteral("Weather/temperatureUnit"), QStringLiteral("celsius")).toString(), {QStringLiteral("celsius"), QStringLiteral("fahrenheit")}, QStringLiteral("celsius"));
    m_weatherRefreshMinutes = qBound(5, value(QStringLiteral("Weather/refreshMinutes"), 20).toInt(), 180);

    if (m_controlCenterPowerCommand.isEmpty())
        m_controlCenterPowerCommand = QStringLiteral("qmlogout");
    if (m_controlCenterSettingsCommand.isEmpty())
        m_controlCenterSettingsCommand = QStringLiteral("systemsettings");
    if (m_launcherCommand.isEmpty()) m_launcherCommand = QStringLiteral("vicinae toggle");
    if (m_clipboardCommand.isEmpty()) m_clipboardCommand = QStringLiteral("vicinae vicinae://launch/clipboard/history");
    if (m_controlCenterDiskUsagePath.isEmpty())
        m_controlCenterDiskUsagePath = QStringLiteral("/");

    setChanged();
}

bool ValenzInfo::save()
{
    QDir().mkpath(QDir::homePath() + QStringLiteral("/.config/valenz"));
    QSettings settings(m_configPath, QSettings::IniFormat);
    settings.setValue(QStringLiteral("Window/barHeight"), m_barHeight);
    settings.setValue(QStringLiteral("Window/barLayerSpacingTop"), m_barLayerSpacingTop);
    settings.setValue(QStringLiteral("Window/barLayerSpacingBottom"), m_barLayerSpacingBottom);
    settings.setValue(QStringLiteral("Window/barLayerSpacingLeft"), m_barLayerSpacingLeft);
    settings.setValue(QStringLiteral("Window/barLayerSpacingRight"), m_barLayerSpacingRight);
    settings.setValue(QStringLiteral("Window/screenPlacement"), m_screenPlacement);
    settings.setValue(QStringLiteral("ControlCenter/iconMode"), m_controlCenterIconMode);
    settings.setValue(QStringLiteral("ColorScheme/lighColors"), m_lightColorScheme);
    settings.setValue(QStringLiteral("ColorScheme/darkColors"), m_darkColorScheme);
    settings.setValue(QStringLiteral("ControlCenter/powerCommand"), m_controlCenterPowerCommand);
    settings.setValue(QStringLiteral("ControlCenter/settingsCommand"), m_controlCenterSettingsCommand);
    settings.setValue(QStringLiteral("Actions/launcherCommand"), m_launcherCommand);
    settings.setValue(QStringLiteral("Actions/clipboardCommand"), m_clipboardCommand);
    settings.setValue(QStringLiteral("ControlCenter/diskUsagePath"), m_controlCenterDiskUsagePath);
    settings.setValue(QStringLiteral("ControlCenter/gpuTemperatureDevice"), m_controlCenterGpuTemperatureDevice);
    settings.setValue(QStringLiteral("Mpris/alwaysVisible"), m_mprisAlwaysVisible);
    settings.setValue(QStringLiteral("Weather/latitude"), m_weatherLatitude);
    settings.setValue(QStringLiteral("Weather/longitude"), m_weatherLongitude);
    settings.setValue(QStringLiteral("Weather/temperatureUnit"), m_weatherTemperatureUnit);
    settings.setValue(QStringLiteral("Weather/refreshMinutes"), m_weatherRefreshMinutes);
    settings.sync();
    return settings.status() == QSettings::NoError;
}
