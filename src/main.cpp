#include <QApplication>
#include <QCoreApplication>
#include <QCommandLineParser>
#include <QDate>
#include <QDebug>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QIcon>
#include <QFileInfo>
#include <QImageReader>
#include <QLoggingCategory>
#include <QLockFile>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlComponent>
#include <QRegularExpression>
#include <QScopedPointer>
#include <QStandardPaths>
#include <QSurfaceFormat>
#include <QTimer>
#include <QUrl>

#include <KLocalizedQmlContext>

#include <KAboutData>
#include <KLocalizedString>

#include <MauiKit4/Core/mauiapp.h>
#include <MauiKit4/FileBrowsing/moduleinfo.h>
#include <MauiKit4/Calendar/moduleinfo.h>
#include <Maui/Core/System/moduleinfo.h>
#include <MauiKit4/Core/moduleinfo.h>
#include <MauiMan4/thememanager.h>

#include "controllers/aboutinfo.h"
#include "controllers/audiocontroller.h"
#include "controllers/systemmanager.h"
#include "controllers/backgroundinfo.h"
#include "controllers/wallpapercontroller.h"
#include "controllers/wallpapercolorscontroller.h"
#include "controllers/bluetoothcontroller.h"
#include "controllers/desklockcontroller.h"
#include "controllers/kdeglobalsinfo.h"
#include "controllers/gtksettingsinfo.h"
#include "controllers/marinainfo.h"
#include "controllers/mimecontroller.h"
#include "controllers/waydroidcontroller.h"
#include "controllers/nudgeosdinfo.h"
#include "controllers/networkcontroller.h"
#include "controllers/qmlgreetcontroller.h"
#include "controllers/qmllogoutcontroller.h"
#include "controllers/valenzinfo.h"
#include "controllers/tomainfo.h"
#include "controllers/powerinfo.h"
#include "controllers/graphicsmodecontroller.h"
#include "controllers/batterycontroller.h"
#include "controllers/hyprsunsetinfo.h"
#include "controllers/hyprlandinfo.h"
#include "controllers/inputmethodscontroller.h"
#include "controllers/autostartcontroller.h"
#include "controllers/environmentcontroller.h"
#include "controllers/flatpakpermissionscontroller.h"
#include "controllers/displayscontroller.h"

static constexpr auto SETTINGS_URI = "org.maui.settings";

// Read the paired sidebar resources without constructing inactive settings pages.
static QVariantMap settingsSearchIndex()
{
    const QRegularExpression sectionPattern(QStringLiteral(R"re(section:\s*"([^"]+)")re"));
    // Only search labels inside the highlighted cards. Dialogs, tooltips and
    // option models can contain text that is absent from the settings page.
    const QRegularExpression comments(QStringLiteral(R"(^[ \t]*//[^\n]*)"), QRegularExpression::MultilineOption);
    const QRegularExpression cardPattern(
        QStringLiteral(R"re(^([ ]*)    color: Window\.window\?\.cardColor\(this\).*?^\1\})re"),
        QRegularExpression::MultilineOption | QRegularExpression::DotMatchesEverythingOption);
    const QRegularExpression labelPattern(
        QStringLiteral(R"re(\b(?:text[12]|label[12]\.text):\s*i18n\("([^"]+)")re"));
    const QRegularExpression modelPattern(
        QStringLiteral(R"re(\b(title|description|headerText|details):\s*i18n\("([^"]+)")re"));
    QVariantMap index;
    QDirIterator pages(QStringLiteral(":/app/maui/settings/src/views/sidebar"),
                       {QStringLiteral("*Page.qml")}, QDir::Files, QDirIterator::Subdirectories);
    while (pages.hasNext()) {
        QFile page(pages.next());
        QString itemPath = page.fileName();
        itemPath.chop(8); // Page.qml
        QFile item(itemPath + QStringLiteral("Item.qml"));
        if (!page.open(QIODevice::ReadOnly) || !item.open(QIODevice::ReadOnly))
            continue;

        const QString section = sectionPattern.match(QString::fromUtf8(item.readAll())).captured(1);
        if (section.isEmpty())
            continue;

        const QString source = QString::fromUtf8(page.readAll()).remove(comments);
        QStringList terms;
        const auto addTerm = [&terms](const QString &message) {
            auto translated = ki18n(message.toUtf8().constData());
            // Leave runtime values out of translated format strings.
            for (int n = 1; message.contains(QStringLiteral("%") + QString::number(n)); ++n)
                translated = translated.subs(QString());
            terms.append(translated.toString());
        };

        auto cards = cardPattern.globalMatch(source);
        while (cards.hasNext()) {
            const QString card = cards.next().captured();
            auto labels = labelPattern.globalMatch(card);
            while (labels.hasNext())
                addTerm(labels.next().captured(1));

            // Repeated cards can bind their labels to translated model fields.
            if (card.contains(QStringLiteral("modelData.title")) || card.contains(QStringLiteral("cardData.headerText"))) {
                auto fields = modelPattern.globalMatch(source);
                while (fields.hasNext()) {
                    const auto field = fields.next();
                    if (card.contains(QStringLiteral("modelData.") + field.captured(1))
                        || card.contains(QStringLiteral("cardData.") + field.captured(1)))
                        addTerm(field.captured(2));
                }
            }
        }
        index.insert(section, terms.join(QLatin1Char('\n')).toLower());
    }
    return index;
}

static int synchronizeVicinaeColorScheme()
{
    MauiMan::ThemeManager theme;
    KdeGlobalsInfo kde;
    WallpaperColorsController controller(&theme, &kde);
    if (!controller.vicinaeAvailable() || !controller.vicinaeSynchronizationEnabled())
        return 0;

    QQmlEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("wallpaperColorsController"), &controller);
    QQmlComponent component(&engine);
    component.setData(QByteArrayLiteral(R"qml(import QtQuick
import org.mauikit.controls as Maui

QtObject {
    property QtObject vicinaeWindowColors: QtObject {
        Maui.Theme.inherit: false
        Maui.Theme.colorSet: Maui.Theme.Window
    }
    property QtObject vicinaeViewColors: QtObject {
        Maui.Theme.inherit: false
        Maui.Theme.colorSet: Maui.Theme.View
    }
    property QtObject vicinaeButtonColors: QtObject {
        Maui.Theme.inherit: false
        Maui.Theme.colorSet: Maui.Theme.Button
    }
    property QtObject vicinaeSelectionColors: QtObject {
        Maui.Theme.inherit: false
        Maui.Theme.colorSet: Maui.Theme.Selection
    }
    property QtObject vicinaeTooltipColors: QtObject {
        Maui.Theme.inherit: false
        Maui.Theme.colorSet: Maui.Theme.Tooltip
    }

    Component.onCompleted: wallpaperColorsController.setVicinaePaletteSources(
        vicinaeWindowColors.Maui.Theme, vicinaeViewColors.Maui.Theme, vicinaeButtonColors.Maui.Theme,
        vicinaeSelectionColors.Maui.Theme, vicinaeTooltipColors.Maui.Theme)

}
)qml"), QUrl());
    const QScopedPointer<QObject> palette(component.create());
    if (!palette) {
        qWarning() << "Failed to load the Vicinae synchronization palette" << component.errors();
        return 1;
    }
    controller.synchronizeVicinaeColorScheme();
    return 0;
}

static int setWallpaperColors(bool enabled)
{
    MauiMan::ThemeManager theme;
    BackgroundInfo background;
    KdeGlobalsInfo kde;
    HyprlandInfo hyprland;
    WallpaperColorsController controller(&theme, &background, &kde, &hyprland);
    theme.setAdaptiveColorSchemeEnabled(enabled);
    controller.setKdeSynchronizationEnabled(enabled);
    controller.synchronize();
    return enabled ? 0 : synchronizeVicinaeColorScheme();
}

static int setWallpaper(const QString &path)
{
    const QString source = QFileInfo(path).canonicalFilePath();
    QImageReader reader(source);
    if (source.isEmpty() || !reader.canRead()) {
        qWarning() << "The wallpaper image is unavailable" << path;
        return 1;
    }

    BackgroundInfo background;
    background.setWallpaperPath(source);
    background.setWallpaperTimeout(0);
    background.setWallpaperOrder(QStringLiteral("default"));
    background.setWallpaperRecursive(false);
    if (!background.save()) {
        qWarning() << "Could not save the wallpaper";
        return 1;
    }

    MauiMan::ThemeManager theme;
    KdeGlobalsInfo kde;
    HyprlandInfo hyprland;
    WallpaperColorsController controller(&theme, &background, &kde, &hyprland);
    return 0;
}

Q_DECL_EXPORT int main(int argc, char *argv[])
{
    QSurfaceFormat format;
    format.setAlphaBufferSize(8);
    QSurfaceFormat::setDefaultFormat(format);

    QApplication app(argc, argv);

    // libpng can report malformed embedded ICC profiles even when the image decodes correctly.
    QLoggingCategory::setFilterRules(QStringLiteral("qt.gui.imageio.warning=false"));

    app.setApplicationName(QStringLiteral("maui-settings"));
    app.setOrganizationName(QStringLiteral("Maui"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("preferences-system")));

    if (app.arguments().contains(QStringLiteral("--synchronize-vicinae")))
        return synchronizeVicinaeColorScheme();

    const int wallpaperOption = app.arguments().indexOf(QStringLiteral("--set-wallpaper-colors"));
    if (wallpaperOption >= 0) {
        const QString value = app.arguments().value(wallpaperOption + 1);
        if (value != QStringLiteral("on") && value != QStringLiteral("off")) {
            qWarning() << "--set-wallpaper-colors requires on or off";
            return 1;
        }
        return setWallpaperColors(value == QStringLiteral("on"));
    }

    const int wallpaperPathOption = app.arguments().indexOf(QStringLiteral("--set-wallpaper"));
    if (wallpaperPathOption >= 0) {
        const QString path = app.arguments().value(wallpaperPathOption + 1);
        if (path.isEmpty()) {
            qWarning() << "--set-wallpaper requires an image path";
            return 1;
        }
        return setWallpaper(path);
    }

    QString instanceDirectory =
        QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
    if (instanceDirectory.isEmpty())
        instanceDirectory =
            QStandardPaths::writableLocation(QStandardPaths::CacheLocation);
    if (instanceDirectory.isEmpty() || !QDir().mkpath(instanceDirectory)) {
        qCritical() << "Maui Settings could not create its single-instance lock directory.";
        return -1;
    }

    QLockFile instanceLock(
        QDir(instanceDirectory).filePath(QStringLiteral("org.maui.settings.lock")));
    if (!instanceLock.tryLock()) {
        if (instanceLock.error() == QLockFile::LockFailedError) {
            qInfo() << "Maui Settings is already running.";
            return 0;
        }

        qCritical() << "Maui Settings could not acquire its single-instance lock.";
        return -1;
    }

    KLocalizedString::setApplicationDomain("maui-settings");

    KAboutData about(QStringLiteral("maui-settings"),
                     i18n("Workspace Settings"),
                     QStringLiteral("4.0.5"),
                     i18n("A simple settings shell built with MauiKit."),
                     KAboutLicense::GPL_V3,
                     i18n("© %1 Made by Nitrux | Built with MauiKit", QString::number(QDate::currentDate().year())),
                     QString::fromUtf8(GIT_BRANCH) + QStringLiteral("/") + QString::fromUtf8(GIT_COMMIT_HASH));

    about.addAuthor(QStringLiteral("Uri Herrera"), i18n("Developer"), QStringLiteral("uri_herrera@nxos.org"));
    about.setHomepage(QStringLiteral("https://nxos.org"));
    about.setOrganizationDomain(QByteArrayLiteral("org.maui.settings"));
    about.setProductName(QByteArrayLiteral("nitrux/maui-settings"));
    about.setProgramLogo(app.windowIcon());
    about.setDesktopFileName(QStringLiteral("org.maui.settings"));

    const auto fileBrowsingData = MauiKitFileBrowsing::aboutData();
    about.addComponent(fileBrowsingData.name(), MauiKitFileBrowsing::buildVersion(), fileBrowsingData.version(), fileBrowsingData.webAddress());
    const auto calendarData = MauiKitCalendar::aboutData();
    about.addComponent(calendarData.name(), MauiKitCalendar::buildVersion(), calendarData.version(), calendarData.webAddress());
    const auto systemData = MauiKitSystem::aboutData();
    const QString systemVersion = systemData.version().isEmpty()
                                      ? MauiKitCore::versionString()
                                      : systemData.version();
    const QString systemBuildVersion = MauiKitSystem::buildVersion().isEmpty()
                                           ? QStringLiteral("n/a")
                                           : MauiKitSystem::buildVersion();
    about.addComponent(systemData.name(),
                       systemBuildVersion,
                       systemVersion,
                       systemData.webAddress());
    KAboutData::setApplicationData(about);
    MauiApp::instance()->setIconName(QStringLiteral("preferences-system"));

    // Keep both Waydroid page data sources alive until the engine destroys its bindings.
    WaydroidController waydroidController;
    AutostartController autostartController;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("settingsSearchIndex"), settingsSearchIndex());
    engine.rootContext()->setContextObject(new KLocalizedQmlContext(&engine));

    SystemManager systemManager;
    engine.rootContext()->setContextProperty(QStringLiteral("systemManager"), &systemManager);

    AudioController audioController;
    engine.rootContext()->setContextProperty(QStringLiteral("audioController"), &audioController);

    AboutInfo aboutInfo;
    engine.rootContext()->setContextProperty(QStringLiteral("aboutInfo"), &aboutInfo);

    BackgroundInfo backgroundInfo;
    engine.rootContext()->setContextProperty(QStringLiteral("backgroundInfo"), &backgroundInfo);

    WallpaperController wallpaperController;
    engine.rootContext()->setContextProperty(QStringLiteral("wallpaperController"), &wallpaperController);

    BluetoothController bluetoothController;
    engine.rootContext()->setContextProperty(QStringLiteral("bluetoothController"), &bluetoothController);

    DesklockController desklockController;
    engine.rootContext()->setContextProperty(QStringLiteral("desklockController"), &desklockController);

    MauiMan::ThemeManager themeInfo;
    engine.rootContext()->setContextProperty(QStringLiteral("themeInfo"), &themeInfo);

    KdeGlobalsInfo kdeGlobalsInfo;
    engine.rootContext()->setContextProperty(QStringLiteral("kdeGlobalsInfo"), &kdeGlobalsInfo);

    InputMethodsController inputMethodsController;
    engine.rootContext()->setContextProperty(QStringLiteral("inputMethodsController"), &inputMethodsController);

    HyprlandInfo hyprlandInfo;
    bool previousTilingEnabled = hyprlandInfo.tilingEnabled();
    const auto syncCsdWithTiling = [&hyprlandInfo, &themeInfo, &previousTilingEnabled]() {
        const bool tilingEnabled = hyprlandInfo.tilingEnabled();
        const bool tilingChanged = tilingEnabled != previousTilingEnabled;
        previousTilingEnabled = tilingEnabled;
        if ((tilingChanged || !tilingEnabled) && themeInfo.enableCSD() != !tilingEnabled)
        {
            themeInfo.setEnableCSD(!tilingEnabled);
        }
    };
    QObject::connect(&hyprlandInfo, &HyprlandInfo::settingsSaved,
                     &themeInfo, syncCsdWithTiling);
    syncCsdWithTiling();
    WallpaperColorsController wallpaperColorsController(&themeInfo, &backgroundInfo, &kdeGlobalsInfo, &hyprlandInfo);
    engine.rootContext()->setContextProperty(QStringLiteral("wallpaperColorsController"), &wallpaperColorsController);

    GtkSettingsInfo gtkSettingsInfo;
    engine.rootContext()->setContextProperty(QStringLiteral("gtkSettingsInfo"), &gtkSettingsInfo);

    MarinaInfo marinaInfo;
    engine.rootContext()->setContextProperty(QStringLiteral("marinaInfo"), &marinaInfo);

    engine.rootContext()->setContextProperty(QStringLiteral("waydroidController"), &waydroidController);

    MimeController mimeController;
    engine.rootContext()->setContextProperty(QStringLiteral("mimeController"), &mimeController);

    NudgeOsdInfo nudgeOsdInfo;
    engine.rootContext()->setContextProperty(QStringLiteral("nudgeOsdInfo"), &nudgeOsdInfo);

    NetworkController networkController;
    engine.rootContext()->setContextProperty(QStringLiteral("networkController"), &networkController);

    QmlGreetController qmlGreetController;
    engine.rootContext()->setContextProperty(QStringLiteral("qmlGreetController"), &qmlGreetController);

    bool greeterSynchronizationPending = false;
    QObject::connect(&wallpaperColorsController,
                     &WallpaperColorsController::greeterSynchronizationRequested,
                     &app, [&] {
        if (!qmlGreetController.wallpaperSynchronized())
        {
            kdeGlobalsInfo.synchronizeGreeter();
            return;
        }

        greeterSynchronizationPending = true;
    });

    QObject::connect(&qmlGreetController, &QmlGreetController::saveSucceeded, &app, [&] {
        if (!greeterSynchronizationPending)
            return;

        greeterSynchronizationPending = false;
        kdeGlobalsInfo.synchronizeGreeter();
    });

    QObject::connect(&qmlGreetController, &QmlGreetController::saveFailed, &app, [&] {
        if (!greeterSynchronizationPending)
            return;

        greeterSynchronizationPending = false;
        kdeGlobalsInfo.synchronizeGreeter();
    });

    QObject::connect(&backgroundInfo, &BackgroundInfo::wallpaperSourceSaved,
                     &qmlGreetController, [&qmlGreetController, &kdeGlobalsInfo, &greeterSynchronizationPending](const QString &path) {
        if (!qmlGreetController.wallpaperSynchronized())
            return;

        qmlGreetController.setWallpaperPath(path);
        const bool saveStarted = qmlGreetController.save();
        if (saveStarted && qmlGreetController.saving())
            return;

        if (greeterSynchronizationPending)
        {
            greeterSynchronizationPending = false;
            kdeGlobalsInfo.synchronizeGreeter();
        }
    });

    QObject::connect(&backgroundInfo, &BackgroundInfo::wallpaperSourceSaved,
                     &desklockController, [&desklockController](const QString &path) {
        if (!desklockController.wallpaperSynchronized())
            return;

        desklockController.setWallpaperPath(path);
        desklockController.save();
    });

    QmlLogoutController qmlLogoutController;
    engine.rootContext()->setContextProperty(QStringLiteral("qmlLogoutController"), &qmlLogoutController);

    ValenzInfo valenzInfo;
    TomaInfo tomaInfo;
    PowerInfo powerInfo;
    GraphicsModeController graphicsModeController;
    BatteryController batteryController;
    HyprsunsetInfo hyprsunsetInfo;
    EnvironmentController environmentController;
    FlatpakPermissionsController flatpakPermissionsController;
    DisplaysController displaysController;
    engine.rootContext()->setContextProperty(QStringLiteral("powerInfo"), &powerInfo);
    engine.rootContext()->setContextProperty(QStringLiteral("graphicsModeController"), &graphicsModeController);
    engine.rootContext()->setContextProperty(QStringLiteral("batteryController"), &batteryController);
    engine.rootContext()->setContextProperty(QStringLiteral("hyprsunsetInfo"), &hyprsunsetInfo);
    engine.rootContext()->setContextProperty(QStringLiteral("hyprlandInfo"), &hyprlandInfo);
    engine.rootContext()->setContextProperty(QStringLiteral("autostartController"), &autostartController);
    engine.rootContext()->setContextProperty(QStringLiteral("environmentController"), &environmentController);
    engine.rootContext()->setContextProperty(QStringLiteral("flatpakPermissionsController"), &flatpakPermissionsController);
    engine.rootContext()->setContextProperty(QStringLiteral("displaysController"), &displaysController);
    engine.rootContext()->setContextProperty(QStringLiteral("valenzInfo"), &valenzInfo);
    engine.rootContext()->setContextProperty(QStringLiteral("tomaInfo"), &tomaInfo);

    const QUrl url(QStringLiteral("qrc:/app/maui/settings/src/main.qml"));
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreated, &app, [url](QObject *obj, const QUrl &objUrl) {
        if (!obj && url == objUrl)
            QCoreApplication::exit(-1);
    }, Qt::QueuedConnection);

    engine.load(url);
    QTimer::singleShot(0, &waydroidController, &WaydroidController::preload);
    return app.exec();
}
