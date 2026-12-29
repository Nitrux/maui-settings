#include "aboutinfo.h"

#include <Maui/Core/System/moduleinfo.h>
#include <MauiKit4/Calendar/moduleinfo.h>
#include <MauiKit4/FileBrowsing/moduleinfo.h>
#ifdef HAVE_MAUIKIT_ACCOUNTS
#include <MauiKit4/Accounts/moduleinfo.h>
#endif
#ifdef HAVE_MAUIKIT_AUDIO
#include <MauiKit4/Audio/moduleinfo.h>
#endif
#ifdef HAVE_MAUIKIT_ARCHIVER
#include <MauiKit4/Archiver/moduleinfo.h>
#endif
#ifdef HAVE_MAUIKIT_DOCUMENTS
#include <MauiKit4/Documents/moduleinfo.h>
#endif
#ifdef HAVE_MAUIKIT_IMAGETOOLS
#include <MauiKit4/ImageTools/moduleinfo.h>
#endif
#ifdef HAVE_MAUIKIT_TEXTEDITOR
#include <MauiKit4/TextEditor/moduleinfo.h>
#endif
#ifdef HAVE_MAUIKIT_TERMINAL
#include <MauiKit4/Terminal/moduleinfo.h>
#endif
#ifdef HAVE_MAUIKIT_SHARE
#include <MauiKit4/Share/moduleinfo.h>
#endif
#ifdef HAVE_MAUIKIT_SAFESTORAGE
#include <MauiKit4/SafeStorage/moduleinfo.h>
#endif

#include <QByteArray>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QLibraryInfo>
#include <QLocale>
#include <QProcess>
#include <QRegularExpression>
#include <QStorageInfo>
#include <QStringList>
#include <QSysInfo>
#include <QTimer>
#include <QFutureWatcher>
#include <QtConcurrentRun>
#include <QVariantMap>
#include <QList>
#ifdef Q_OS_LINUX
#include <sys/sysinfo.h>
#include <sys/utsname.h>
#endif

namespace
{
QString envValue(const char *name)
{
    return QString::fromUtf8(qgetenv(name)).trimmed();
}

QString firstExistingPath(const QStringList &paths)
{
    for (const QString &path : paths)
    {
        if (QFileInfo::exists(path))
            return path;
    }

    return {};
}

QString trimQuotedValue(const QString &line)
{
    const int equalsIndex = line.indexOf(QLatin1Char('='));
    if (equalsIndex < 0)
        return {};

    QString value = line.mid(equalsIndex + 1).trimmed();
    if (value.startsWith(QLatin1Char('"')) && value.endsWith(QLatin1Char('"')) && value.size() >= 2)
        value = value.mid(1, value.size() - 2);

    return value;
}

QString readKeyValue(const QString &path, const QString &key)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
        return {};

    const QString prefix = key + QLatin1Char('=');
    while (!file.atEnd())
    {
        const QString line = QString::fromUtf8(file.readLine()).trimmed();
        if (!line.startsWith(prefix))
            continue;

        const QString value = trimQuotedValue(line);
        if (!value.isEmpty())
            return value;
    }

    return {};
}

QString readMemInfoValueKBFromPath(const QString &path, const QString &key)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
        return {};

    const QString prefix = key + QLatin1Char(':');
    while (!file.atEnd())
    {
        const QString line = QString::fromUtf8(file.readLine()).trimmed();
        if (!line.startsWith(prefix))
            continue;

        QString value = line.section(QLatin1Char(':'), 1).trimmed();
        const int spaceIndex = value.indexOf(QLatin1Char(' '));
        if (spaceIndex > 0)
            value = value.left(spaceIndex);

        return value;
    }

    return {};
}

QString readCpuModelFromPath(const QString &path)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
        return {};

    // /proc/cpuinfo can report size 0, so read until no more data is returned.
    while (true)
    {
        const QByteArray rawLine = file.readLine();
        if (rawLine.isEmpty())
            break;
        const QString line = QString::fromUtf8(rawLine).trimmed();
        if (!line.toLower().contains(QStringLiteral("model name")))
            continue;

        const int separatorIndex = line.indexOf(QLatin1Char(':'));
        if (separatorIndex < 0)
            continue;

        const QString value = line.mid(separatorIndex + 1).trimmed();
        if (!value.isEmpty())
            return value;
    }

    return {};
}

QString readableDataSize(qint64 bytes)
{
    return QLocale().formattedDataSize(bytes);
}

QString formatSession(const QString &sessionType, const QString &desktop)
{
    if (sessionType.isEmpty() && desktop.isEmpty())
        return QStringLiteral("Unknown session");

    if (sessionType.isEmpty())
        return desktop;
    if (desktop.isEmpty())
        return sessionType;

    return QStringLiteral("%1 / %2").arg(sessionType, desktop);
}

#ifdef Q_OS_LINUX
qint64 systemMemoryTotalKB()
{
    struct sysinfo info;
    if (sysinfo(&info) != 0)
        return 0;

    return (static_cast<qint64>(info.totalram) * static_cast<qint64>(info.mem_unit)) / 1024;
}

qint64 systemMemoryAvailableKB()
{
    struct sysinfo info;
    if (sysinfo(&info) != 0)
        return 0;

    return (static_cast<qint64>(info.freeram) + static_cast<qint64>(info.bufferram)) * static_cast<qint64>(info.mem_unit) / 1024;
}
#endif

QString normalizeDevicePath(const QString &devicePath)
{
    if (devicePath.isEmpty())
        return {};

    const QFileInfo deviceInfo(devicePath);
    const QString canonical = deviceInfo.canonicalFilePath();
    return canonical.isEmpty() ? devicePath : canonical;
}

QString readSysfsText(const QString &path)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
        return {};

    return QString::fromUtf8(file.readAll()).trimmed();
}

qint64 readSysfsInteger(const QString &path)
{
    bool ok = false;
    const qint64 value = readSysfsText(path).toLongLong(&ok);
    return ok ? value : 0;
}

QString diskNameFromDevicePath(const QString &devicePath)
{
    return QFileInfo(devicePath).fileName();
}

QString diskNameFromPartitionName(const QString &partitionName)
{
    if (partitionName.startsWith(QStringLiteral("nvme")) || partitionName.startsWith(QStringLiteral("mmcblk")))
    {
        const int separatorIndex = partitionName.lastIndexOf(QLatin1Char('p'));
        if (separatorIndex > 0)
            return partitionName.left(separatorIndex);
    }
    else if (partitionName.startsWith(QStringLiteral("sd")) || partitionName.startsWith(QStringLiteral("hd")) || partitionName.startsWith(QStringLiteral("vd")) || partitionName.startsWith(QStringLiteral("xvd")))
    {
        int index = partitionName.size() - 1;
        while (index >= 0 && partitionName.at(index).isDigit())
            --index;

        if (index >= 0 && index < partitionName.size() - 1)
            return partitionName.left(index + 1);
    }

    return partitionName;
}

QString diskDevicePath(const QString &diskName)
{
    return QStringLiteral("/dev/") + diskName;
}

QString diskDisplayName(const QString &diskName)
{
    const QString basePath = QStringLiteral("/sys/class/block/") + diskName + QStringLiteral("/device/");
    const QString model = readSysfsText(basePath + QStringLiteral("model")).simplified();
    const QString vendor = readSysfsText(basePath + QStringLiteral("vendor")).simplified();

    if (!model.isEmpty())
        return model;
    if (!vendor.isEmpty())
        return QStringLiteral("%1 %2").arg(vendor, diskName);

    return diskName;
}

QString diskTypeLabel(const QString &diskName)
{
    if (diskName.startsWith(QStringLiteral("nvme")))
        return QStringLiteral("nvme");

    const QString removable = readSysfsText(QStringLiteral("/sys/class/block/") + diskName + QStringLiteral("/removable"));
    if (removable == QStringLiteral("1"))
        return QStringLiteral("usb");

    const QString rotational = readSysfsText(QStringLiteral("/sys/class/block/") + diskName + QStringLiteral("/queue/rotational"));
    if (rotational == QStringLiteral("1"))
        return QStringLiteral("hdd");
    if (rotational == QStringLiteral("0"))
        return QStringLiteral("ssd");

    return QStringLiteral("disk");
}

qint64 diskTotalBytes(const QString &diskName)
{
    return readSysfsInteger(QStringLiteral("/sys/class/block/") + diskName + QStringLiteral("/size")) * 512;
}

bool isGpuController(const QString &className)
{
    const QString lowerClass = className.toLower();
    return lowerClass.contains(QStringLiteral("vga compatible controller")) || lowerClass.contains(QStringLiteral("3d controller")) || lowerClass.contains(QStringLiteral("display controller"));
}

QString cleanGpuModel(const QString &description)
{
    QString model = description.trimmed();
    model.remove(QRegularExpression(QStringLiteral(R"(\s+\(rev [^)]+\)$)")));
    model.remove(QRegularExpression(QStringLiteral(R"(\s+\[[0-9a-fA-F]{4}:[0-9a-fA-F]{4}\]$)")));

    const QRegularExpression bracketedName(QStringLiteral(R"(\[([^\]]+)\])"));
    QRegularExpressionMatchIterator matches = bracketedName.globalMatch(model);
    QString productName;
    while (matches.hasNext())
    {
        const QString candidate = matches.next().captured(1).trimmed();
        if (candidate.contains(QRegularExpression(QStringLiteral(R"(^[0-9a-fA-F]{4}:[0-9a-fA-F]{4}$)"))))
            continue;
        if (candidate.compare(QStringLiteral("AMD/ATI"), Qt::CaseInsensitive) == 0)
            continue;
        productName = candidate;
    }

    if (!productName.isEmpty())
        return productName.simplified();

    model.remove(QRegularExpression(QStringLiteral(R"(^[^:]+:\s*)")));
    return model.simplified();
}

QVariantMap graphicsDeviceToMap(const QString &address, const QString &model, const QString &driver)
{
    const QString safeDriver = driver.isEmpty() ? QStringLiteral("Unknown driver") : driver;

    QVariantMap data;
    data.insert(QStringLiteral("title"), model.isEmpty() ? address : model);
    data.insert(QStringLiteral("address"), address);
    data.insert(QStringLiteral("driver"), safeDriver);
    data.insert(QStringLiteral("subtitle"), QStringLiteral("%1 • %2").arg(safeDriver, address));
    return data;
}

QVariantList graphicsDeviceList()
{
    QProcess process;
    process.start(QStringLiteral("lspci"), {QStringLiteral("-Dnnk")});
    if (!process.waitForFinished(3000) || process.exitStatus() != QProcess::NormalExit || process.exitCode() != 0)
        return {};

    const QString output = QString::fromUtf8(process.readAllStandardOutput());
    const QStringList lines = output.split(QRegularExpression(QStringLiteral(R"(\r?\n)")), Qt::SkipEmptyParts);
    QVariantList devices;

    QString currentAddress;
    QString currentClass;
    QString currentDescription;
    QString currentDriver;

    const QRegularExpression headerRegex(QStringLiteral(R"(^([0-9a-fA-F:.]+)\s+([^:]+):\s*(.*)$)"));

    auto commit = [&]() {
        if (!currentAddress.isEmpty() && isGpuController(currentClass))
            devices.append(graphicsDeviceToMap(currentAddress, cleanGpuModel(currentDescription), currentDriver));

        currentAddress.clear();
        currentClass.clear();
        currentDescription.clear();
        currentDriver.clear();
    };

    for (const QString &line : lines)
    {
        if (line.startsWith(QLatin1Char(' ')) || line.startsWith(QLatin1Char('\t')))
        {
            if (line.contains(QStringLiteral("Kernel driver in use:")))
            {
                const QString driver = line.section(QLatin1Char(':'), 1).trimmed();
                if (!driver.isEmpty())
                    currentDriver = driver;
            }
            continue;
        }

        commit();

        const QRegularExpressionMatch match = headerRegex.match(line);
        if (!match.hasMatch())
            continue;

        currentAddress = match.captured(1);
        currentClass = match.captured(2);
        currentDescription = match.captured(3);
    }

    commit();
    return devices;
}

bool isPhysicalDisk(const QString &diskName)
{
    if (!QFileInfo::exists(QStringLiteral("/sys/class/block/") + diskName + QStringLiteral("/device")))
        return false;

    if (QFileInfo::exists(QStringLiteral("/sys/class/block/") + diskName + QStringLiteral("/partition")))
        return false;

    const QString uevent = readSysfsText(QStringLiteral("/sys/class/block/") + diskName + QStringLiteral("/uevent"));
    if (!uevent.isEmpty() && !uevent.contains(QStringLiteral("DEVTYPE=disk")))
        return false;

    return diskTotalBytes(diskName) > 0;
}

QString storageUsageSummary(qint64 usedBytes, qint64 totalBytes)
{
    const QString totalText = totalBytes > 0 ? readableDataSize(totalBytes) : QStringLiteral("Unavailable");
    const QString usedText = usedBytes >= 0 ? readableDataSize(usedBytes) : QStringLiteral("Unavailable");
    return QStringLiteral("%1 used of %2 total").arg(usedText, totalText);
}

QVariantMap storageDeviceToMap(const QString &diskName, const QList<QStorageInfo> &mountedVolumes)
{
    const QString devicePath = diskDevicePath(diskName);
    const qint64 totalBytes = diskTotalBytes(diskName);
    qint64 usedBytes = 0;
    bool hasUsage = false;
    QStringList mountPoints;
    QStringList seenPartitionDevices;

    for (const QStorageInfo &storage : mountedVolumes)
    {
        if (!storage.isValid() || !storage.isReady())
            continue;

        const QString partitionDevice = normalizeDevicePath(QString::fromUtf8(storage.device()));
        if (!partitionDevice.startsWith(QStringLiteral("/dev/")))
            continue;

        if (seenPartitionDevices.contains(partitionDevice))
            continue;
        seenPartitionDevices.append(partitionDevice);

        const QString partitionName = diskNameFromDevicePath(partitionDevice);
        if (diskNameFromPartitionName(partitionName) != diskName)
            continue;

        const QString mountPoint = storage.rootPath();
        if (!mountPoint.isEmpty() && !mountPoints.contains(mountPoint))
            mountPoints.append(mountPoint);

        const qint64 partitionTotal = storage.bytesTotal();
        const qint64 partitionAvailable = storage.bytesAvailable();
        if (partitionTotal > 0 && partitionAvailable >= 0)
        {
            usedBytes += qMax<qint64>(0, partitionTotal - partitionAvailable);
            hasUsage = true;
        }
    }

    mountPoints.sort();

    QVariantMap data;
    data.insert(QStringLiteral("title"), diskDisplayName(diskName));
    data.insert(QStringLiteral("devicePath"), devicePath);
    data.insert(QStringLiteral("deviceType"), diskTypeLabel(diskName));
    data.insert(QStringLiteral("mountPoints"), mountPoints.join(QStringLiteral(", ")));
    data.insert(QStringLiteral("subtitle"), mountPoints.isEmpty() ? QStringLiteral("%1 • %2").arg(devicePath, diskTypeLabel(diskName))
                                                                     : QStringLiteral("%1 • %2 • mounted at %3").arg(devicePath, diskTypeLabel(diskName), mountPoints.join(QStringLiteral(", "))));
    const bool hasTotal = totalBytes > 0;
    const bool showUsage = hasUsage && hasTotal;
    const qint64 displayUsedBytes = showUsage ? usedBytes : 0;
    const qint64 displayAvailableBytes = hasTotal ? qMax<qint64>(0, totalBytes - displayUsedBytes) : -1;

    data.insert(QStringLiteral("used"), showUsage ? readableDataSize(displayUsedBytes) : QStringLiteral("Unavailable"));
    data.insert(QStringLiteral("available"), showUsage ? readableDataSize(displayAvailableBytes) : QStringLiteral("Unavailable"));
    data.insert(QStringLiteral("total"), hasTotal ? readableDataSize(totalBytes) : QStringLiteral("Unavailable"));
    data.insert(QStringLiteral("usageSummary"), showUsage ? storageUsageSummary(displayUsedBytes, totalBytes) : QStringLiteral("Usage unavailable"));
    data.insert(QStringLiteral("usageFraction"), showUsage ? qBound(0.0, static_cast<double>(usedBytes) / static_cast<double>(totalBytes), 1.0) : 0.0);
    data.insert(QStringLiteral("indeterminate"), false);
    return data;
}

QVariantList storageDeviceList()
{
    const QList<QStorageInfo> mountedVolumes = QStorageInfo::mountedVolumes();
    const QStringList diskNames = QDir(QStringLiteral("/sys/class/block")).entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);

    QVariantList devices;
    for (const QString &diskName : diskNames)
    {
        if (!isPhysicalDisk(diskName))
            continue;

        devices.append(storageDeviceToMap(diskName, mountedVolumes));
    }

    return devices;
}
} // namespace

QVariantList AboutInfo::graphicsDeviceList()
{
    return ::graphicsDeviceList();
}

AboutInfo::AboutInfo(QObject *parent)
    : QObject(parent)
{
    m_storageTimer.setInterval(2000);
    connect(&m_storageTimer, &QTimer::timeout, this, &AboutInfo::refreshStorageDevices);
}

bool AboutInfo::active() const
{
    return m_active;
}

void AboutInfo::setActive(bool active)
{
    if (m_active == active)
        return;
    m_active = active;
    Q_EMIT activeChanged();
    if (!active)
    {
        m_storageTimer.stop();
        return;
    }
    initialize();
    refreshStorageDevices();
    m_storageTimer.start();
}

void AboutInfo::initialize()
{
    if (m_initialized)
        return;
    m_initialized = true;
    auto *watcher = new QFutureWatcher<QVariantMap>(this);
    connect(watcher, &QFutureWatcher<QVariantMap>::finished, this, [this, watcher]() {
        m_information = watcher->result();
        m_graphicsDevices = m_information.value(QStringLiteral("graphicsDevices")).toList();
        watcher->deleteLater();
        Q_EMIT informationChanged();
    });
    watcher->setFuture(QtConcurrent::run(&AboutInfo::readInformation));
}

QVariantMap AboutInfo::frameworkVersions() const
{
    return m_information.value(QStringLiteral("frameworkVersions")).toMap();
}

QVariantMap AboutInfo::readFrameworkVersions()
{
    QVariantMap versions;
    const auto addVersion = [&versions](const QString &name, const QString &version, const QString &build) {
        static const QRegularExpression hashPattern(QStringLiteral("^[0-9a-fA-F]{4,64}$"));
        const QString hash = build.section(QLatin1Char('/'), -1);
        if (!version.isEmpty())
            versions.insert(name, hashPattern.match(hash).hasMatch() ? version + QStringLiteral(" (%1)").arg(hash) : version);
    };
    addVersion(QStringLiteral("Calendar"), MauiKitCalendar::versionString(), MauiKitCalendar::buildVersion());
    addVersion(QStringLiteral("FileBrowsing"), MauiKitFileBrowsing::versionString(), MauiKitFileBrowsing::buildVersion());
    addVersion(QStringLiteral("System"), MauiKitSystem::versionString(), MauiKitSystem::buildVersion());
#ifdef HAVE_MAUIKIT_ACCOUNTS
    addVersion(QStringLiteral("Accounts"), MauiKitAccounts::versionString(), MauiKitAccounts::buildVersion());
#endif
#ifdef HAVE_MAUIKIT_AUDIO
    addVersion(QStringLiteral("Audio"), MauiKitAudio::versionString(), MauiKitAudio::buildVersion());
#endif
#ifdef HAVE_MAUIKIT_ARCHIVER
    addVersion(QStringLiteral("Archiver"), MauiKitArchiver::versionString(), MauiKitArchiver::buildVersion());
#endif
#ifdef HAVE_MAUIKIT_DOCUMENTS
    addVersion(QStringLiteral("Documents"), MauiKitDocuments::versionString(), MauiKitDocuments::buildVersion());
#endif
#ifdef HAVE_MAUIKIT_IMAGETOOLS
    addVersion(QStringLiteral("ImageTools"), MauiKitImageTools::versionString(), MauiKitImageTools::buildVersion());
#endif
#ifdef HAVE_MAUIKIT_TEXTEDITOR
    addVersion(QStringLiteral("TextEditor"), MauiKitTextEditor::versionString(), MauiKitTextEditor::buildVersion());
#endif
#ifdef HAVE_MAUIKIT_TERMINAL
    addVersion(QStringLiteral("Terminal"), MauiKitTerminal::versionString(), MauiKitTerminal::buildVersion());
#endif
#ifdef HAVE_MAUIKIT_SHARE
    addVersion(QStringLiteral("Share"), MauiKitShare::versionString(), MauiKitShare::buildVersion());
#endif
#ifdef HAVE_MAUIKIT_SAFESTORAGE
    addVersion(QStringLiteral("SafeStorage"), MauiKitSafeStorage::versionString(), MauiKitSafeStorage::buildVersion());
#endif

    const QStringList libraries = {QStringLiteral("Accounts"), QStringLiteral("Audio"), QStringLiteral("Archiver"),
                                   QStringLiteral("Calendar"), QStringLiteral("Documents"), QStringLiteral("FileBrowsing"),
                                   QStringLiteral("ImageTools"), QStringLiteral("TextEditor"), QStringLiteral("Terminal"),
                                   QStringLiteral("System"), QStringLiteral("Share"), QStringLiteral("SafeStorage")};
    const QStringList directories = {QStringLiteral(MAUIKIT_PACKAGE_DIR),
                                     QLibraryInfo::path(QLibraryInfo::LibrariesPath) + QStringLiteral("/cmake")};
    static const QRegularExpression versionLine(QStringLiteral(R"re((?m)^\s*set\(PACKAGE_VERSION\s+"([^"]+)"\))re"));
    for (const auto &library : libraries)
    {
        if (versions.contains(library))
            continue;

        QString package = QStringLiteral("MauiKit") + library;
        if (library != QStringLiteral("System"))
            package += QLatin1Char('4');

        for (const auto &directory : directories)
        {
            QFile file(QDir(directory).filePath(package + QLatin1Char('/') + package + QStringLiteral("ConfigVersion.cmake")));
            if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
                continue;
            const auto match = versionLine.match(QString::fromUtf8(file.readAll()));
            if (match.hasMatch())
            {
                versions.insert(library, match.captured(1));
                break;
            }
        }
    }

    return versions;
}

QString AboutInfo::formatBytes(qint64 bytes)
{
    return readableDataSize(bytes);
}

QString AboutInfo::readReleaseValue(const QString &path, const QString &key)
{
    return readKeyValue(path, key);
}

qint64 AboutInfo::readMemInfoValueKB(const QString &key)
{
    const QString value = readMemInfoValueKBFromPath(QStringLiteral("/proc/meminfo"), key);
    if (!value.isEmpty())
        return value.toLongLong();

#ifdef Q_OS_LINUX
    if (key == QStringLiteral("MemTotal"))
        return systemMemoryTotalKB();
    if (key == QStringLiteral("MemAvailable"))
        return systemMemoryAvailableKB();
#endif

    return 0;
}

QString AboutInfo::readCpuModel()
{
    const QString path = firstExistingPath({QStringLiteral("/proc/cpuinfo")});
    return path.isEmpty() ? QString() : readCpuModelFromPath(path);
}

QVariantMap AboutInfo::readInformation()
{
    const QString releasePath = firstExistingPath({QStringLiteral("/etc/os-release"), QStringLiteral("/usr/lib/os-release")});
    const QString distribution = releasePath.isEmpty() ? QString() : readReleaseValue(releasePath, QStringLiteral("NAME"));
    const QString version = releasePath.isEmpty() ? QString() : readReleaseValue(releasePath, QStringLiteral("VERSION"));
    const QString host = QSysInfo::machineHostName();
    const QString cpu = readCpuModel();
    struct utsname systemInfo {};
    const QString architecture = ::uname(&systemInfo) == 0 ? QString::fromLocal8Bit(systemInfo.machine) : QString();
    const qint64 total = readMemInfoValueKB(QStringLiteral("MemTotal"));
    const qint64 available = readMemInfoValueKB(QStringLiteral("MemAvailable"));
    return {
        {QStringLiteral("frameworkVersions"), readFrameworkVersions()},
        {QStringLiteral("osDistribution"), distribution.isEmpty() ? QStringLiteral("Unknown operating system") : distribution},
        {QStringLiteral("osVersion"), version.isEmpty() ? QStringLiteral("Unknown version") : version},
        {QStringLiteral("osKernel"), QStringLiteral("%1 %2").arg(QSysInfo::kernelType(), QSysInfo::kernelVersion())},
        {QStringLiteral("osSession"), formatSession(envValue("XDG_SESSION_TYPE"), envValue("XDG_CURRENT_DESKTOP"))},
        {QStringLiteral("hostName"), host.isEmpty() ? QStringLiteral("Unknown host") : host},
        {QStringLiteral("cpuModel"), cpu.isEmpty() ? QStringLiteral("Unknown CPU") : cpu},
        {QStringLiteral("cpuArchitecture"), architecture.isEmpty() ? QStringLiteral("Unknown architecture") : architecture},
        {QStringLiteral("memoryTotal"), total <= 0 ? QStringLiteral("Unknown total memory") : formatBytes(total * 1024)},
        {QStringLiteral("memoryAvailable"), available <= 0 ? QStringLiteral("Unknown available memory") : formatBytes(available * 1024)},
        {QStringLiteral("graphicsDevices"), graphicsDeviceList()}
    };
}

QString AboutInfo::osDistribution() const
{
    return m_information.value(QStringLiteral("osDistribution"), QStringLiteral("Unknown operating system")).toString();
}

QString AboutInfo::osVersion() const
{
    return m_information.value(QStringLiteral("osVersion"), QStringLiteral("Unknown version")).toString();
}

QString AboutInfo::osKernel() const
{
    return m_information.value(QStringLiteral("osKernel")).toString();
}

QString AboutInfo::osSession() const
{
    return m_information.value(QStringLiteral("osSession")).toString();
}

QString AboutInfo::hostName() const
{
    return m_information.value(QStringLiteral("hostName"), QStringLiteral("Unknown host")).toString();
}

QString AboutInfo::cpuModel() const
{
    return m_information.value(QStringLiteral("cpuModel"), QStringLiteral("Unknown CPU")).toString();
}

QString AboutInfo::cpuArchitecture() const
{
    return m_information.value(QStringLiteral("cpuArchitecture"), QStringLiteral("Unknown architecture")).toString();
}

QVariantList AboutInfo::graphicsDevices() const
{
    return m_graphicsDevices;
}

QString AboutInfo::memoryTotal() const
{
    return m_information.value(QStringLiteral("memoryTotal"), QStringLiteral("Unknown total memory")).toString();
}

QString AboutInfo::memoryAvailable() const
{
    return m_information.value(QStringLiteral("memoryAvailable"), QStringLiteral("Unknown available memory")).toString();
}

void AboutInfo::refreshStorageDevices()
{
    if (!m_active || m_storageRefreshRunning)
        return;
    m_storageRefreshRunning = true;
    auto *watcher = new QFutureWatcher<QVariantList>(this);
    connect(watcher, &QFutureWatcher<QVariantList>::finished, this, [this, watcher]() {
        const auto devices = watcher->result();
        watcher->deleteLater();
        m_storageRefreshRunning = false;
        if (!m_active || devices == m_storageDevices)
            return;
        m_storageDevices = devices;
        Q_EMIT storageDevicesChanged();
    });
    watcher->setFuture(QtConcurrent::run(&storageDeviceList));
}

QVariantList AboutInfo::storageDevices() const
{
    return m_storageDevices;
}

QVariantList AboutInfo::storageVolumes() const
{
    return m_storageDevices;
}
