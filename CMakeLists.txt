cmake_minimum_required(VERSION 3.20)

project(maui-settings VERSION 4.0.5 LANGUAGES CXX)

if(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
    set(CMAKE_INSTALL_PREFIX "/usr" CACHE PATH "Install path prefix" FORCE)
endif()

set(APP_NAME maui-settings)
set(QT_MAJOR_VERSION 6)
set(REQUIRED_QT_VERSION 6.9)
set(REQUIRED_KF_VERSION 6.13.0)
set(REQUIRED_MAUIKIT_VERSION 4.0.5)

find_package(ECM ${REQUIRED_KF_VERSION} REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})

include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)
include(CheckCXXCompilerFlag)
include(ECMSourceVersionControl)

find_package(Qt6 ${REQUIRED_QT_VERSION} REQUIRED COMPONENTS Core Concurrent DBus Gui Network Qml Quick Widgets)
find_package(X11 REQUIRED COMPONENTS Xcursor)

if(ECM_SOURCE_UNDER_VERSION_CONTROL)
    execute_process(
        COMMAND git rev-parse --abbrev-ref HEAD
        WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
        OUTPUT_VARIABLE GIT_BRANCH
        OUTPUT_STRIP_TRAILING_WHITESPACE)

    execute_process(
        COMMAND git rev-parse --short HEAD
        WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
        OUTPUT_VARIABLE GIT_COMMIT_HASH
        OUTPUT_STRIP_TRAILING_WHITESPACE)

    if(NOT "$ENV{GITHUB_HEAD_REF}" STREQUAL "")
        set(GIT_BRANCH "$ENV{GITHUB_HEAD_REF}")
    elseif(NOT "$ENV{GITHUB_REF_NAME}" STREQUAL "")
        set(GIT_BRANCH "$ENV{GITHUB_REF_NAME}")
    endif()
elseif(NOT "$ENV{GITHUB_REF_NAME}" STREQUAL "" AND NOT "$ENV{GITHUB_SHA}" STREQUAL "")
    if(NOT "$ENV{GITHUB_HEAD_REF}" STREQUAL "")
        set(GIT_BRANCH "$ENV{GITHUB_HEAD_REF}")
    else()
        set(GIT_BRANCH "$ENV{GITHUB_REF_NAME}")
    endif()
    string(SUBSTRING "$ENV{GITHUB_SHA}" 0 7 GIT_COMMIT_HASH)
else()
    set(GIT_BRANCH "Stable")
    set(GIT_COMMIT_HASH "0.0.1")
endif()

if(GIT_COMMIT_HASH STREQUAL "" AND NOT "$ENV{GITHUB_SHA}" STREQUAL "")
    string(SUBSTRING "$ENV{GITHUB_SHA}" 0 7 GIT_COMMIT_HASH)
endif()

add_definitions(-DGIT_COMMIT_HASH="${GIT_COMMIT_HASH}")
add_definitions(-DGIT_BRANCH="${GIT_BRANCH}")

if(QT_KNOWN_POLICY_QTP0004)
    qt_policy(SET QTP0004 NEW)
endif()

find_package(KF6 ${REQUIRED_KF_VERSION} REQUIRED COMPONENTS Auth BluezQt ColorScheme Config CoreAddons I18n NetworkManagerQt)
set(QT_NO_PRIVATE_MODULE_WARNING ON CACHE BOOL
    "MauiKit uses Qt's private WaylandClient API" FORCE)
find_package(MauiKit4 ${REQUIRED_MAUIKIT_VERSION} REQUIRED COMPONENTS FileBrowsing)
find_package(MauiKitCalendar4 ${REQUIRED_MAUIKIT_VERSION} REQUIRED)
find_package(MauiKitSystemControl ${REQUIRED_MAUIKIT_VERSION} REQUIRED)
find_package(MauiKitSystemNetwork ${REQUIRED_MAUIKIT_VERSION} REQUIRED)
find_package(MauiMan4 REQUIRED)

remove_definitions(-DQT_NO_CAST_FROM_ASCII -DQT_STRICT_ITERATORS -DQT_NO_CAST_FROM_BYTEARRAY -DQT_NO_URL_CAST_FROM_STRING)

set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")
foreach(config Debug Release RelWithDebInfo MinSizeRel)
    string(TOUPPER "${config}" config_upper)
    set(CMAKE_RUNTIME_OUTPUT_DIRECTORY_${config_upper} "${CMAKE_BINARY_DIR}/bin")
endforeach()

if(NOT CMAKE_CROSSCOMPILING)
    string(TOLOWER "${CMAKE_HOST_SYSTEM_PROCESSOR}" _host_processor)
    if(_host_processor MATCHES "^(x86_64|amd64)$")
        check_cxx_compiler_flag("-march=x86-64-v3" MAUI_SETTINGS_HAS_X86_64_V3)
        if(MAUI_SETTINGS_HAS_X86_64_V3)
            add_compile_options($<$<COMPILE_LANGUAGE:CXX>:-march=x86-64-v3>)
        endif()
    endif()
endif()

set(settings_SRCS
    src/main.cpp
    src/controllers/aboutinfo.cpp
    src/controllers/audiocontroller.cpp
    src/controllers/audiocontroller.h
    src/controllers/systemmanager.cpp
    src/controllers/backgroundinfo.cpp
    src/controllers/wallpapercontroller.cpp
    src/controllers/wallpapercontroller.h
    src/controllers/wallpapercolorscontroller.cpp
    src/controllers/wallpapercolorscontroller.h
    src/controllers/bluetoothcontroller.cpp
    src/controllers/desklockcontroller.cpp
    src/controllers/kdeglobalsinfo.cpp
    src/controllers/themeimport.cpp
    src/controllers/gtksettingsinfo.cpp
    src/controllers/qmlgreetcontroller.cpp
    src/controllers/qmllogoutcontroller.cpp
    src/controllers/qmllogoutcontroller.h
    src/controllers/marinainfo.cpp
    src/controllers/mimecontroller.cpp
    src/controllers/waydroidcontroller.cpp
    src/helpers/waydroid.cpp
    src/controllers/nudgeosdinfo.cpp
    src/controllers/networkcontroller.cpp
    src/controllers/valenzinfo.cpp
    src/controllers/tomainfo.cpp
    src/controllers/tomainfo.h
    src/controllers/powerinfo.cpp
    src/controllers/powerinfo.h
    src/controllers/graphicsmodecontroller.cpp
    src/controllers/graphicsmodecontroller.h
    src/controllers/batterycontroller.cpp
    src/controllers/batterycontroller.h
    src/controllers/hyprsunsetinfo.cpp
    src/controllers/hyprsunsetinfo.h
    src/controllers/inputmethodscontroller.cpp
    src/controllers/inputmethodscontroller.h
    src/controllers/hyprlandinfo.cpp
    src/controllers/hyprlandinfo.h
    src/controllers/hyprlandkeybinds.cpp
    src/controllers/hyprlandkeybinds.h
    src/controllers/hyprlanddevices.cpp
    src/controllers/hyprlanddevices.h
    src/controllers/hyprlandrules.cpp
    src/controllers/hyprlandrules.h
    src/controllers/autostartcontroller.cpp
    src/controllers/autostartcontroller.h
    src/controllers/environmentcontroller.cpp
    src/controllers/environmentcontroller.h
    src/controllers/flatpakpermissionscontroller.cpp
    src/controllers/flatpakpermissionscontroller.h
    src/controllers/displayscontroller.cpp
    src/controllers/displayscontroller.h
)

qt_add_executable(${APP_NAME}
    MANUAL_FINALIZATION
    ${settings_SRCS}
)

target_compile_features(${APP_NAME} PRIVATE cxx_std_23)

set(QMLGREET_HELPER_TARGET maui-settings-qmlgreet-helper)
set(QMLGREET_HELPER_ID org.maui.settings.qmlgreet)

add_executable(${QMLGREET_HELPER_TARGET}
    src/helpers/qmlgreethelper.cpp
    src/helpers/systemfilepersistence.cpp
)
target_compile_features(${QMLGREET_HELPER_TARGET} PRIVATE cxx_std_23)
target_link_libraries(${QMLGREET_HELPER_TARGET} PRIVATE KF6::AuthCore Qt6::Core)
install(TARGETS ${QMLGREET_HELPER_TARGET} DESTINATION ${KAUTH_HELPER_INSTALL_DIR})
kauth_install_helper_files(${QMLGREET_HELPER_TARGET} ${QMLGREET_HELPER_ID} root)
kauth_install_actions(${QMLGREET_HELPER_ID} src/helpers/org.maui.settings.qmlgreet.actions)

set(DATETIME_HELPER_TARGET maui-settings-datetime-helper)
set(DATETIME_HELPER_ID org.maui.settings.datetime)
add_executable(${DATETIME_HELPER_TARGET}
    src/helpers/datetimehelper.cpp
    src/helpers/datetimehelper.h
    src/helpers/systemfilepersistence.cpp
)
target_compile_features(${DATETIME_HELPER_TARGET} PRIVATE cxx_std_23)
target_link_libraries(${DATETIME_HELPER_TARGET} PRIVATE KF6::AuthCore Qt6::Core)

find_package(PkgConfig REQUIRED)
pkg_check_modules(ARCHIVE REQUIRED IMPORTED_TARGET libarchive)
set_source_files_properties(src/controllers/themeimport.cpp PROPERTIES COMPILE_OPTIONS "-fexceptions" SKIP_PRECOMPILE_HEADERS ON)

pkg_check_modules(GTK3 QUIET IMPORTED_TARGET gtk+-3.0)
if(GTK3_FOUND)
    add_executable(maui-settings-gtk3-preview-helper
        src/helpers/gtkpreviewhelper.cpp
    )
    target_compile_features(maui-settings-gtk3-preview-helper PRIVATE cxx_std_23)
    target_compile_definitions(maui-settings-gtk3-preview-helper PRIVATE MAUI_SETTINGS_GTK3)
    target_link_libraries(maui-settings-gtk3-preview-helper PRIVATE PkgConfig::GTK3)
    install(TARGETS maui-settings-gtk3-preview-helper DESTINATION ${KDE_INSTALL_BINDIR})
endif()

pkg_check_modules(GTK4 QUIET IMPORTED_TARGET gtk4)
if(GTK4_FOUND)
    add_executable(maui-settings-gtk4-preview-helper
        src/helpers/gtkpreviewhelper.cpp
    )
    target_compile_features(maui-settings-gtk4-preview-helper PRIVATE cxx_std_23)
    target_compile_definitions(maui-settings-gtk4-preview-helper PRIVATE MAUI_SETTINGS_GTK4)
    target_link_libraries(maui-settings-gtk4-preview-helper PRIVATE PkgConfig::GTK4)
    install(TARGETS maui-settings-gtk4-preview-helper DESTINATION ${KDE_INSTALL_BINDIR})
endif()

pkg_check_modules(PWQUALITY REQUIRED IMPORTED_TARGET pwquality)
target_link_libraries(${DATETIME_HELPER_TARGET} PRIVATE PkgConfig::PWQUALITY)
target_compile_definitions(${DATETIME_HELPER_TARGET} PRIVATE MAUI_SETTINGS_HAS_PWQUALITY)
install(TARGETS ${DATETIME_HELPER_TARGET} DESTINATION ${KAUTH_HELPER_INSTALL_DIR})
kauth_install_helper_files(${DATETIME_HELPER_TARGET} ${DATETIME_HELPER_ID} root)
kauth_install_actions(${DATETIME_HELPER_ID} src/helpers/org.maui.settings.datetime.actions)

set(GRAPHICS_HELPER_TARGET maui-settings-graphics-helper)
set(GRAPHICS_HELPER_ID org.maui.settings.graphics)
add_executable(${GRAPHICS_HELPER_TARGET}
    src/helpers/graphicsmodehelper.cpp
    src/helpers/graphicsmodehelper.h
)
target_compile_features(${GRAPHICS_HELPER_TARGET} PRIVATE cxx_std_23)
target_link_libraries(${GRAPHICS_HELPER_TARGET} PRIVATE KF6::AuthCore Qt6::Core)
install(TARGETS ${GRAPHICS_HELPER_TARGET} DESTINATION ${KAUTH_HELPER_INSTALL_DIR})
kauth_install_helper_files(${GRAPHICS_HELPER_TARGET} ${GRAPHICS_HELPER_ID} root)
kauth_install_actions(${GRAPHICS_HELPER_ID} src/helpers/org.maui.settings.graphics.actions)

set(WAYDROID_HELPER_ID org.maui.settings.waydroid)
add_library(waydroid-images STATIC src/helpers/waydroidimages.cpp)
target_link_libraries(waydroid-images PUBLIC Qt6::Core)
target_compile_features(waydroid-images PUBLIC cxx_std_23)
add_executable(maui-settings-waydroid-helper src/helpers/waydroidhelper.cpp)
set_target_properties(maui-settings-waydroid-helper PROPERTIES AUTOMOC ON)
target_link_libraries(maui-settings-waydroid-helper PRIVATE waydroid-images Qt6::DBus KF6::AuthCore)
install(TARGETS maui-settings-waydroid-helper DESTINATION ${KAUTH_HELPER_INSTALL_DIR})
kauth_install_helper_files(maui-settings-waydroid-helper ${WAYDROID_HELPER_ID} root)
kauth_install_actions(${WAYDROID_HELPER_ID} src/helpers/org.maui.settings.waydroid.actions)

add_executable(maui-settings-waydroid src/helpers/waydroidrecovery.cpp)
target_link_libraries(maui-settings-waydroid PRIVATE waydroid-images)
install(TARGETS maui-settings-waydroid DESTINATION libexec)

configure_file(org.maui.settings.desktop.in
    ${CMAKE_CURRENT_BINARY_DIR}/org.maui.settings.desktop
    @ONLY
)

qt_add_qml_module(${APP_NAME} URI app.maui.settings
    NO_PLUGIN
    NO_IMPORT_SCAN
    RESOURCE_PREFIX /
    QML_FILES
    src/main.qml
    src/views/Sidebar.qml
    src/views/sidebar/general/GeneralGroup.qml
    src/views/sidebar/general/SystemItem.qml
    src/views/sidebar/general/SystemPage.qml
    src/views/sidebar/general/AboutItem.qml
    src/views/sidebar/general/AboutPage.qml
    src/views/sidebar/general/AccessibilityItem.qml
    src/views/sidebar/general/AccessibilityPage.qml
    src/views/sidebar/appearance/AppearanceGroup.qml
    src/views/sidebar/appearance/BackgroundItem.qml
    src/views/sidebar/appearance/BackgroundPage.qml
    src/views/sidebar/appearance/ThemeItem.qml
    src/views/sidebar/appearance/ThemePage.qml
    src/views/sidebar/desktop_shell/DesktopShellGroup.qml
    src/views/sidebar/desktop_shell/MarinaItem.qml
    src/views/sidebar/desktop_shell/MarinaPage.qml
    src/views/sidebar/desktop_shell/ValenzItem.qml
    src/views/sidebar/desktop_shell/ValenzPage.qml
    src/views/sidebar/desktop_shell/NudgeOsdItem.qml
    src/views/sidebar/desktop_shell/NudgeOsdPage.qml
    src/views/sidebar/desktop_shell/WindowCompositorItem.qml
    src/views/sidebar/desktop_shell/WindowCompositorPage.qml
    src/views/sidebar/applications/ApplicationsGroup.qml
    src/views/sidebar/applications/DefaultsItem.qml
    src/views/sidebar/applications/DefaultsPage.qml
    src/views/sidebar/applications/DefaultAppsItem.qml
    src/views/sidebar/applications/DefaultAppsPage.qml
    src/views/sidebar/applications/WaydroidItem.qml
    src/views/sidebar/applications/WaydroidPage.qml
    src/views/sidebar/applications/ActionBusyIndicator.qml
    src/views/sidebar/applications/ActionOperationLabel.qml
    src/views/sidebar/connectivity/ConnectivityGroup.qml
    src/views/sidebar/connectivity/BluetoothItem.qml
    src/views/sidebar/connectivity/BluetoothPage.qml
    src/views/sidebar/connectivity/NetworkItem.qml
    src/views/sidebar/connectivity/NetworkPage.qml
    src/views/sidebar/hardware_sound/HardwareSoundGroup.qml
    src/views/sidebar/hardware_sound/AudioItem.qml
    src/views/sidebar/hardware_sound/AudioPage.qml
    src/views/sidebar/hardware_sound/PerformanceItem.qml
    src/views/sidebar/hardware_sound/PerformancePage.qml
    src/views/sidebar/hardware_sound/InputDevicesItem.qml
    src/views/sidebar/hardware_sound/InputDevicesPage.qml
    src/views/sidebar/hardware_sound/BatteryItem.qml
    src/views/sidebar/hardware_sound/BatteryPage.qml
    src/views/sidebar/hardware_sound/DisplaysItem.qml
    src/views/sidebar/hardware_sound/DisplaysPage.qml
    src/views/sidebar/security_login/SecurityLoginGroup.qml
    src/views/sidebar/security_login/GreeterItem.qml
    src/views/sidebar/security_login/GreeterPage.qml
    src/views/sidebar/security_login/LockScreenItem.qml
    src/views/sidebar/security_login/LockScreenPage.qml
    src/views/sidebar/security_login/LogoutMenuItem.qml
    src/views/sidebar/security_login/LogoutMenuPage.qml
    src/views/sidebar/security_login/AutostartItem.qml
    src/views/sidebar/security_login/AutostartPage.qml
    src/views/sidebar/security_login/EnvironmentVariablesItem.qml
    src/views/sidebar/security_login/EnvironmentVariablesPage.qml
    src/views/sidebar/security_login/FlatpakPermissionsItem.qml
    src/views/sidebar/security_login/FlatpakPermissionsPage.qml
)

get_filename_component(MAUIKIT_PACKAGE_DIR "${MauiKit4_DIR}" DIRECTORY)
target_compile_definitions(${APP_NAME} PRIVATE MAUIKIT_PACKAGE_DIR="${MAUIKIT_PACKAGE_DIR}")

foreach(framework IN ITEMS Accounts Audio Archiver Documents ImageTools TextEditor Terminal Share SafeStorage)
    find_package(MauiKit${framework}4 QUIET)
    foreach(namespace IN ITEMS MauiKit4 MauiKit)
        if(TARGET ${namespace}::${framework})
            target_link_libraries(${APP_NAME} PRIVATE ${namespace}::${framework})
            string(TOUPPER "${framework}" framework_upper)
            target_compile_definitions(${APP_NAME} PRIVATE HAVE_MAUIKIT_${framework_upper})
            break()
        endif()
    endforeach()
endforeach()

target_link_libraries(${APP_NAME}
    PRIVATE
    PkgConfig::PWQUALITY
    PkgConfig::ARCHIVE
    MauiKit4
    MauiKit4::FileBrowsing
    MauiKit4::Calendar
    MauiKitSystem::Control
    MauiKitSystem::Network
    MauiMan4::MauiMan4
    Qt6::Core
    Qt6::Concurrent
    Qt6::DBus
    Qt6::Gui
    Qt6::Network
    Qt6::Qml
    Qt6::Quick
    Qt6::Widgets
    X11::Xcursor
    KF6::AuthCore
    KF6::BluezQt
    KF6::ConfigCore
    KF6::ConfigGui
    KF6::ColorScheme
    KF6::CoreAddons
    KF6::I18n
    KF6::I18nQml
    KF6::NetworkManagerQt
)

target_precompile_headers(${APP_NAME} PRIVATE
    <QtCore>
    <QtGui>
    <QtQml>
    <QtQuick>
)

add_executable(maui-settings-input-methods
    src/services/inputmethodsconfig.cpp
    src/services/inputmethods.cpp
    src/services/inputmethods.h)
target_compile_features(maui-settings-input-methods PRIVATE cxx_std_23)
target_link_libraries(maui-settings-input-methods PRIVATE Qt6::Core Qt6::DBus KF6::I18n)
install(TARGETS maui-settings-input-methods RUNTIME DESTINATION ${KDE_INSTALL_BINDIR})
configure_file(src/services/org.maui.Settings.InputMethods.service.in
    org.maui.Settings.InputMethods.service @ONLY)
install(FILES ${CMAKE_CURRENT_BINARY_DIR}/org.maui.Settings.InputMethods.service
    DESTINATION ${KDE_INSTALL_DATADIR}/dbus-1/services)

install(TARGETS ${APP_NAME} ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})
install(PROGRAMS ${CMAKE_CURRENT_BINARY_DIR}/org.maui.settings.desktop
        DESTINATION ${KDE_INSTALL_APPDIR})

if(NOT TARGET uninstall)
    configure_file(
        "${CMAKE_CURRENT_SOURCE_DIR}/cmake_uninstall.cmake.in"
        "${CMAKE_CURRENT_BINARY_DIR}/cmake_uninstall.cmake"
        IMMEDIATE
        @ONLY)

    add_custom_target(uninstall
        COMMAND ${CMAKE_COMMAND} -P "${CMAKE_CURRENT_BINARY_DIR}/cmake_uninstall.cmake")
endif()

option(MAUI_SETTINGS_BUILD_TESTS "Build startup discovery regression tests" OFF)
if(MAUI_SETTINGS_BUILD_TESTS)
    enable_testing()
    add_subdirectory(tests)
endif()

qt_finalize_target(${APP_NAME})

# Generated translation catalogs.
include("${CMAKE_CURRENT_SOURCE_DIR}/translations/Translations.cmake" OPTIONAL)
