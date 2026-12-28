import QtQuick
import QtCore
import QtQuick.Controls
import QtQuick.Layouts

import org.mauikit.controls as Maui

import "views"

Maui.ApplicationWindow
{
    id: root
    readonly property real toolbarSeparatorPadding: _sidebarSeparator.topPadding
    title: root.sectionTitle(root.currentSection)
    color: "transparent"
    background: null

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

    Binding
    {
        target: aboutInfo
        property: "active"
        value: root.visible && root.currentSection === "general-about"
    }

    property string currentSection: "general-about"
    property string filterQuery: ""
    property var pendingResetPage: null

    readonly property bool recoveringWaydroid: waydroidController.busy && waydroidController.action === "recover"
    onRecoveringWaydroidChanged: {
        if (!recoveringWaydroid && !waydroidController.error)
            root.notify("dialog-ok", i18n("Waydroid"), i18n("The Waydroid container service is responding again."))
    }

    readonly property bool repairingWaydroid: waydroidController.busy && waydroidController.action === "repair"
    onRepairingWaydroidChanged: {
        if (!repairingWaydroid && !waydroidController.error && waydroidController.state.installed)
            root.notify("dialog-ok", i18n("Waydroid"), i18n("Waydroid images repaired."))
    }

    readonly property bool checkingWaydroid: waydroidController.busy && waydroidController.action === "check"
    onCheckingWaydroidChanged: {
        if (!checkingWaydroid && !waydroidController.error && waydroidController.state.update === false)
            root.notify("dialog-ok", i18n("Waydroid"), i18n("Android is up to date."))
    }

    readonly property bool exportingWaydroid: waydroidController.busy && waydroidController.action === "export"
    onExportingWaydroidChanged: {
        if (!exportingWaydroid && !waydroidController.error && waydroidController.state.file)
            root.notify("dialog-ok", i18n("Waydroid"), i18n("Saved to %1", waydroidController.state.file))
    }

    readonly property var errorController: {
        switch (currentSection) {
        case "applications-defaults": return mimeController
        case "applications-waydroid":
        case "security-login-autostart": return autostartController
        case "security-login-environment-variables": return environmentController
        case "security-login-flatpak-permissions": return flatpakPermissionsController
        default: return null
        }
    }
    Connections {
        target: root.errorController
        function onErrorMessageChanged() { root.showPageError() }
    }
    onErrorControllerChanged: Qt.callLater(root.showPageError)

    function showPageError() {
        if (!errorController || !errorController.errorMessage)
            return
        const title = errorController === mimeController ? i18n("Could Not Update Defaults")
            : errorController === environmentController ? i18n("Could Not Update Environment")
            : errorController === flatpakPermissionsController ? i18n("Flatpak Permissions")
            : i18n("Autostart Status")
        root.notify("dialog-error", title, errorController.errorMessage)
        errorController.clearError()
    }

    // Keep the retry action alive if the user leaves the page while the toast is open.
    property Action retryWaydroidRead: Action {
        text: i18n("Retry")
        onTriggered: waydroidController.probe()
    }
    readonly property string waydroidError: waydroidController.error
    property string notifiedWaydroidError: ""
    onWaydroidErrorChanged: showWaydroidError()
    onCurrentSectionChanged: showWaydroidError()

    function showWaydroidError()
    {
        if (!waydroidError) {
            notifiedWaydroidError = ""
            return
        }
        if (currentSection !== "applications-waydroid" || waydroidError === notifiedWaydroidError)
            return
        notifiedWaydroidError = waydroidError
        root.notify("dialog-error", i18n("Waydroid"), waydroidError,
                    waydroidController.state.status ? [] : [retryWaydroidRead])
    }

    function cardColor(card)
    {
        const background = card.Maui.Theme.alternateBackgroundColor
        if (!sidebar.query || !cardMatches(card))
            return background

        const accent = card.Maui.Theme.highlightColor
        return Qt.tint(background, Qt.rgba(accent.r, accent.g, accent.b, 0.25))
    }

    function cardMatches(item)
    {
        if (!item.visible)
            return false

        if (item instanceof Maui.SectionHeader || item instanceof Maui.SectionItem || item instanceof Maui.FlexSectionItem)
        {
            if ((item.label1.visible && item.label1.text.toLowerCase().includes(sidebar.query))
                || (item.label2.visible && item.label2.text.toLowerCase().includes(sidebar.query)))
                return true
        }

        for (let child of item.children)
        {
            if (cardMatches(child))
                return true
        }
        return false
    }

    function currentSettingsPage()
    {
        switch (root.currentSection)
        {
        case "general-system":
            return _systemPageLoader.item
        case "appearance-background":
            return _backgroundPageLoader.item
        case "appearance-theme":
            return _themePageLoader.item
        case "desktop-valenz":
            return _valenzPageLoader.item
        case "desktop-nudge-osd":
            return _nudgeOsdPageLoader.item
        case "desktop-marina":
            return _marinaPageLoader.item
        case "desktop-window-compositor":
            return _windowCompositorPageLoader.item
        case "hardware-sound-input":
            return _inputDevicesPageLoader.item
        case "general-accessibility":
            return _accessibilityPageLoader.item
        case "applications-defaults":
            return _defaultsPageLoader.item
        case "applications-default-apps":
            return _defaultAppsPageLoader.item
        case "applications-waydroid":
            return _waydroidPageLoader.item
        case "connectivity-network":
            return _networkPageLoader.item
        case "connectivity-bluetooth":
            return _bluetoothPageLoader.item
        case "hardware-sound-performance":
            return _performancePageLoader.item
        case "hardware-sound-audio":
            return _audioPageLoader.item
        case "hardware-sound-battery":
            return _batteryPageLoader.item
        case "hardware-sound-displays":
            return _displaysPageLoader.item
        case "security-login-lock-screen":
            return _lockScreenPageLoader.item
        case "security-login-logout-menu":
            return _logoutMenuPageLoader.item
        case "security-login-autostart":
            return _autostartPageLoader.item
        case "security-login-environment-variables":
            return _environmentVariablesPageLoader.item
        case "security-login-flatpak-permissions":
            return _flatpakPermissionsPageLoader.item
        case "security-login-greeter":
            return _greeterPageLoader.item
        default:
            return null
        }
    }

    function reloadCurrentSettings()
    {
        const settingsPage = currentSettingsPage()
        if (settingsPage && typeof settingsPage.reloadSettings === "function")
            settingsPage.reloadSettings()
    }

    function currentSettingsSaveAvailable()
    {
        const settingsPage = currentSettingsPage()
        return !settingsPage || typeof settingsPage.saveAvailable === "undefined"
            ? true : settingsPage.saveAvailable
    }

    function saveCurrentSettings()
    {
        const settingsPage = currentSettingsPage()
        if (settingsPage && typeof settingsPage.saveSettings === "function")
        {
            const saved = settingsPage.saveSettings()

            if (!saved)
                return
        }
    }

    function currentSettingsResetSupported()
    {
        const settingsPage = currentSettingsPage()
        return settingsPage
            && typeof settingsPage.resetAvailable !== "undefined"
            && typeof settingsPage.resetSettings === "function"
    }

    function currentSettingsResetAvailable()
    {
        const settingsPage = currentSettingsPage()
        return currentSettingsResetSupported() && settingsPage.resetAvailable
    }

    function requestResetCurrentSettings()
    {
        root.pendingResetPage = currentSettingsPage()
        if (root.pendingResetPage)
            _resetSettingsDialog.open()
    }

    function resetCurrentSettings()
    {
        if (root.pendingResetPage && typeof root.pendingResetPage.resetSettings === "function")
            root.pendingResetPage.resetSettings()

        root.pendingResetPage = null
    }

    function sectionTitle(section)
    {
        switch (section)
        {
        case "general-system":
            return i18n("System")
        case "general-about":
            return i18n("About")
        case "appearance-background":
            return i18n("Background")
        case "appearance-theme":
            return i18n("Theme")
        case "desktop-valenz":
            return i18n("Valenz Settings")
        case "desktop-nudge-osd":
            return i18n("NudgeOSD Settings")
        case "desktop-marina":
            return i18n("Marina Settings")
        case "desktop-window-compositor":
            return i18n("Window Compositor")
        case "applications-defaults":
            return i18n("MIME Defaults")
        case "applications-default-apps":
            return i18n("Default Applications")
        case "applications-waydroid":
            return i18n("Waydroid")
        case "applications-cache":
            return i18n("Cache")
        case "connectivity-bluetooth":
            return i18n("Bluetooth")
        case "connectivity-network":
            return i18n("Network")
        case "hardware-sound-audio":
            return i18n("Audio")
        case "hardware-sound-battery":
            return i18n("Battery")
        case "hardware-sound-displays":
            return i18n("Displays")
        case "hardware-sound-input":
            return i18n("Input Devices")
        case "hardware-sound-form-factor":
            return i18n("Form Factor")
        case "general-accessibility":
            return i18n("Accessibility")
        case "security-login-greeter":
            return i18n("Greeter")
        case "security-login-lock-screen":
            return i18n("Lock Screen")
        case "security-login-logout-menu":
            return i18n("Logout Menu")
        case "security-login-autostart":
            return i18n("Autostart")
        case "security-login-environment-variables":
            return i18n("Environment Variables")
        case "security-login-flatpak-permissions":
            return i18n("Flatpak Permissions")
        default:
            return i18n("General")
        }
    }

    Maui.WindowBlur
    {
        view: root
        geometry: Qt.rect(0, 0, root.width, root.height)
        windowRadius: Maui.Style.radiusV
        enabled: true
    }

    Rectangle
    {
        anchors.fill: parent
        color: Maui.Theme.backgroundColor
        opacity: 0.76
        radius: Maui.Style.radiusV
    }

    Maui.SideBarView
    {
        id: shell
        anchors.fill: parent
        background: null

        Maui.Theme.colorSet: Maui.Theme.Window

        sideBar.preferredWidth: Maui.Style.units.gridUnit * 12
        sideBar.minimumWidth: Maui.Style.units.gridUnit * 12
        sideBar.animationDuration: Maui.Style.units.longDuration
        sideBar.autoHide: true
        sideBar.autoShow: true
        sideBar.floats: sideBar.collapsed

        sideBarContent: Item
        {
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            anchors.rightMargin: 0

            Sidebar
            {
                id: sidebar
                anchors.fill: parent
                anchors.rightMargin: 0
                currentSection: root.currentSection
                filterQuery: root.filterQuery
                onFilterEdited: (text) => root.filterQuery = text
                onSectionSelected: (section) =>
                {
                    root.currentSection = section
                }
            }
        }

        Maui.PageLayout
        {
            id: page
            anchors.fill: parent
            clip: true
            background: null

            split: false
            splitIn: ToolBar.Header
            altHeader: Maui.Handy.isMobile
            Maui.Controls.showCSD: true

            headBar.visible: true
            headBar.forceCenterMiddleContent: false
            headBar.preferredHeight: Maui.Style.rowHeightAlt
            headBar.topPadding: Maui.Style.defaultPadding
            headBar.bottomPadding: Maui.Style.defaultPadding
            headerMargins: Maui.Handy.isMobile ? 0 : Maui.Style.contentMargins
            footerMargins: headerMargins
            footBar.preferredHeight: Maui.Style.rowHeightAlt
            footBar.topPadding: Maui.Style.defaultPadding
            footBar.bottomPadding: Maui.Style.defaultPadding

            Maui.Theme.colorSet: Maui.Theme.View

            headBar.leftContent: [
                Loader
                {
                    id: _sidebarToggleLoader
                    asynchronous: false
                    active: !!shell.sideBar
                    visible: active

                    sourceComponent: ToolButton
                    {
                        icon.name: shell.sideBar.visible ? "sidebar-collapse" : "sidebar-expand"
                        display: ToolButton.IconOnly
                        id: _sidebarToggleButton
                        checked: sidebarOpen
                        property bool sidebarOpen: shell.sideBar.visible

                        Connections {
                            target: shell.sideBar
                            function onOpened() { _sidebarToggleButton.sidebarOpen = true }
                            function onClosed() { _sidebarToggleButton.sidebarOpen = false }
                        }
                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: i18n("Toggle sidebar")
                        onClicked:
                        {
                            const nextVisible = !shell.sideBar.visible
                            if (nextVisible)
                                shell.sideBar.open()
                            else
                                shell.sideBar.close()
                        }
                    }
                },

                ToolSeparator
                {
                    id: _sidebarSeparator
                    visible: _sidebarToggleLoader.active
                    topPadding: 10
                    bottomPadding: 10
                },

                Loader
                {
                    id: _defaultsAddLoader
                    asynchronous: false
                    active: root.currentSection === "applications-defaults"
                    visible: active

                    sourceComponent: ToolButton
                    {
                        icon.name: "list-add"
                        display: ToolButton.IconOnly
                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: i18n("Add association")
                        onClicked:
                        {
                            if (_defaultsPageLoader.item)
                                _defaultsPageLoader.item.addAssociation()
                        }
                    }
                },

                Loader
                {
                    id: _bluetoothSaveLoader
                    asynchronous: false
                    active: root.currentSection === "connectivity-bluetooth"
                    visible: active

                    sourceComponent: ToolButton
                    {
                        icon.name: "document-save"
                        enabled: _bluetoothPageLoader.item
                                 && _bluetoothPageLoader.item.adapterNameSaveAvailable
                        display: ToolButton.IconOnly
                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: i18n("Save settings")
                        onClicked:
                        {
                            if (_bluetoothPageLoader.item)
                                _bluetoothPageLoader.item.saveAdapterName()
                        }
                    }
                },

                Loader
                {
                    id: _settingsActionsLoader
                    asynchronous: false
                    active: root.currentSection === "general-system" || root.currentSection === "appearance-background" || root.currentSection === "appearance-theme" || root.currentSection === "desktop-valenz" || root.currentSection === "desktop-nudge-osd" || root.currentSection === "desktop-marina" || root.currentSection === "desktop-window-compositor" || root.currentSection === "applications-default-apps" || root.currentSection === "applications-waydroid" || root.currentSection === "general-accessibility" || root.currentSection === "security-login-greeter" || root.currentSection === "security-login-lock-screen" || root.currentSection === "security-login-logout-menu" || root.currentSection === "security-login-autostart" || root.currentSection === "security-login-environment-variables" || root.currentSection === "security-login-flatpak-permissions" || root.currentSection === "hardware-sound-displays" || root.currentSection === "hardware-sound-input" || root.currentSection === "hardware-sound-performance"
                    visible: active

                    sourceComponent: RowLayout
                    {
                        spacing: Maui.Style.space.small

                        ToolButton
                        {
                            icon.name: "view-refresh"
                            display: ToolButton.IconOnly
                            ToolTip.delay: 1000
                            ToolTip.timeout: 5000
                            ToolTip.visible: hovered
                            ToolTip.text: i18n("Reload settings")
                            onClicked: root.reloadCurrentSettings()
                        }

                        ToolButton
                        {
                            icon.name: "document-save"
                            enabled: root.currentSettingsSaveAvailable()
                            display: ToolButton.IconOnly
                            ToolTip.delay: 1000
                            ToolTip.timeout: 5000
                            ToolTip.visible: hovered
                            ToolTip.text: i18n("Save settings")
                            onClicked: root.saveCurrentSettings()
                        }

                        ToolButton
                        {
                            visible: root.currentSettingsResetSupported()
                            enabled: root.currentSettingsResetAvailable()
                            icon.name: "edit-undo"
                            display: ToolButton.IconOnly
                            ToolTip.delay: 1000
                            ToolTip.timeout: 5000
                            ToolTip.visible: hovered
                            ToolTip.text: i18n("Reset settings to defaults")
                            onClicked: root.requestResetCurrentSettings()
                        }

                        ToolSeparator
                        {
                            visible: root.currentSection === "desktop-window-compositor"
                            topPadding: 10
                            bottomPadding: 10
                        }

                        ToolButton
                        {
                            visible: root.currentSection === "desktop-window-compositor"
                            icon.name: "list-add"
                            display: ToolButton.IconOnly
                            ToolTip.delay: 1000
                            ToolTip.timeout: 5000
                            ToolTip.visible: hovered
                            ToolTip.text: i18n("Add window rule")
                            onClicked: if (_windowCompositorPageLoader.item) _windowCompositorPageLoader.item.addWindowRule()
                        }

                        ToolSeparator
                        {
                            visible: root.currentSection === "general-system"
                            topPadding: 10
                            bottomPadding: 10
                        }

                        ToolButton
                        {
                            visible: root.currentSection === "general-system"
                            icon.name: "list-add"
                            display: ToolButton.IconOnly
                            ToolTip.delay: 1000
                            ToolTip.timeout: 5000
                            ToolTip.visible: hovered
                            ToolTip.text: i18n("Add user")
                            onClicked: if (_systemPageLoader.item) _systemPageLoader.item.openAddUserDialog()
                        }
                    }
                },

                ToolSeparator
                {
                    visible: _autostartAddLoader.active
                    topPadding: 10
                    bottomPadding: 10
                },

                Loader
                {
                    id: _autostartAddLoader
                    asynchronous: false
                    active: root.currentSection === "security-login-autostart"
                    visible: active

                    sourceComponent: ToolButton
                    {
                        icon.name: "list-add"
                        display: ToolButton.IconOnly
                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: i18n("Add autostart command")
                        onClicked:
                        {
                            if (_autostartPageLoader.item)
                                _autostartPageLoader.item.openAddDialog()
                        }
                    }
                },

                ToolSeparator
                {
                    visible: _environmentVariablesAddLoader.active
                    topPadding: 10
                    bottomPadding: 10
                },

                Loader
                {
                    id: _environmentVariablesAddLoader
                    asynchronous: false
                    active: root.currentSection === "security-login-environment-variables"
                    visible: active

                    sourceComponent: ToolButton
                    {
                        icon.name: "list-add"
                        display: ToolButton.IconOnly
                        ToolTip.delay: 1000
                        ToolTip.timeout: 5000
                        ToolTip.visible: hovered
                        ToolTip.text: i18n("Add environment variable")
                        onClicked:
                        {
                            if (_environmentVariablesPageLoader.item)
                                _environmentVariablesPageLoader.item.openAddDialog()
                        }
                    }
                }
            ]

            headBar.middleContent: Item { implicitWidth: 0; implicitHeight: 0 }

            headBar.rightContent: [

                ToolSeparator
                {
                    topPadding: 10
                    bottomPadding: 10
                },

                Loader
                {
                    id: _mainMenuLoader
                    asynchronous: false
                    active: true
                    visible: true

                    sourceComponent: Maui.ToolButtonMenu
                    {
                        icon.name: "overflow-menu"

                        MenuItem
                        {
                            text: i18n("About")
                            icon.name: "documentinfo"
                            onTriggered: Maui.App.aboutDialog()
                        }
                    }
                }
            ]

            Item
            {
                anchors.fill: parent
                Item
                {
                    id: _contentArea
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom

                    Loader
                    {
                        id: _systemPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "general-system"
                        visible: active
                        source: active ? "views/sidebar/general/SystemPage.qml" : ""
                    }

                    Loader
                    {
                        anchors.fill: parent
                        active: root.currentSection === "general-about"
                        visible: active
                        source: active ? "views/sidebar/general/AboutPage.qml" : ""
                    }

                    Loader
                    {
                        id: _backgroundPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "appearance-background"
                        visible: active
                        source: active ? "views/sidebar/appearance/BackgroundPage.qml" : ""
                    }

                    Loader
                    {
                        id: _themePageLoader
                        anchors.fill: parent
                        active: root.currentSection === "appearance-theme"
                        visible: active
                        source: active ? "views/sidebar/appearance/ThemePage.qml" : ""
                    }

                    Loader
                    {
                        id: _valenzPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "desktop-valenz"
                        visible: active
                        source: active ? "views/sidebar/desktop_shell/ValenzPage.qml" : ""
                    }

                    Loader
                    {
                        id: _nudgeOsdPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "desktop-nudge-osd"
                        visible: active
                        source: active ? "views/sidebar/desktop_shell/NudgeOsdPage.qml" : ""
                    }

                    Loader
                    {
                        id: _marinaPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "desktop-marina"
                        visible: active
                        source: active ? "views/sidebar/desktop_shell/MarinaPage.qml" : ""
                    }

                    Loader
                    {
                        id: _windowCompositorPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "desktop-window-compositor"
                        visible: active
                        source: active ? "views/sidebar/desktop_shell/WindowCompositorPage.qml" : ""
                    }

                    Loader
                    {
                        id: _accessibilityPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "general-accessibility"
                        visible: active
                        source: active ? "views/sidebar/general/AccessibilityPage.qml" : ""
                    }

                    Loader
                    {
                        id: _defaultsPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "applications-defaults"
                        visible: active
                        source: active ? "views/sidebar/applications/DefaultsPage.qml" : ""
                    }

                    Loader
                    {
                        id: _defaultAppsPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "applications-default-apps"
                        visible: active
                        source: active ? "views/sidebar/applications/DefaultAppsPage.qml" : ""
                    }

                    Loader
                    {
                        id: _waydroidPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "applications-waydroid"
                        visible: active
                        source: active ? "views/sidebar/applications/WaydroidPage.qml" : ""
                    }

                    Loader
                    {
                        id: _networkPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "connectivity-network" || item
                        visible: root.currentSection === "connectivity-network"
                        source: "views/sidebar/connectivity/NetworkPage.qml"
                    }

                    Loader
                    {
                        id: _bluetoothPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "connectivity-bluetooth" || item
                        visible: root.currentSection === "connectivity-bluetooth"
                        source: "views/sidebar/connectivity/BluetoothPage.qml"
                    }

                    Loader
                    {
                        id: _performancePageLoader
                        anchors.fill: parent
                        active: root.currentSection === "hardware-sound-performance" || item
                        visible: root.currentSection === "hardware-sound-performance"
                        source: "views/sidebar/hardware_sound/PerformancePage.qml"
                    }

                    Loader
                    {
                        id: _audioPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "hardware-sound-audio" || item
                        visible: root.currentSection === "hardware-sound-audio"
                        source: "views/sidebar/hardware_sound/AudioPage.qml"
                    }

                    Loader
                    {
                        id: _batteryPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "hardware-sound-battery" || item
                        visible: root.currentSection === "hardware-sound-battery"
                        source: "views/sidebar/hardware_sound/BatteryPage.qml"
                    }

                    Loader
                    {
                        id: _displaysPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "hardware-sound-displays"
                        visible: active
                        source: active ? "views/sidebar/hardware_sound/DisplaysPage.qml" : ""
                    }

                    Loader
                    {
                        id: _inputDevicesPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "hardware-sound-input"
                        visible: active
                        source: active ? "views/sidebar/hardware_sound/InputDevicesPage.qml" : ""
                    }

                    Loader
                    {
                        id: _greeterPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "security-login-greeter"
                        visible: active
                        source: active ? "views/sidebar/security_login/GreeterPage.qml" : ""
                    }
                    Loader
                    {
                        id: _lockScreenPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "security-login-lock-screen"
                        visible: active
                        source: active ? "views/sidebar/security_login/LockScreenPage.qml" : ""
                    }

                    Loader
                    {
                        id: _logoutMenuPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "security-login-logout-menu"
                        visible: active
                        source: active ? "views/sidebar/security_login/LogoutMenuPage.qml" : ""
                    }

                    Loader
                    {
                        id: _autostartPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "security-login-autostart"
                        visible: active
                        source: active ? "views/sidebar/security_login/AutostartPage.qml" : ""
                    }

                    Loader
                    {
                        id: _environmentVariablesPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "security-login-environment-variables"
                        visible: active
                        source: active ? "views/sidebar/security_login/EnvironmentVariablesPage.qml" : ""
                    }

                    Loader
                    {
                        id: _flatpakPermissionsPageLoader
                        anchors.fill: parent
                        active: root.currentSection === "security-login-flatpak-permissions"
                        visible: active
                        source: active ? "views/sidebar/security_login/FlatpakPermissionsPage.qml" : ""
                    }

                    Maui.Holder
                    {
                        anchors.centerIn: parent
                        width: Math.min(parent.width - Maui.Style.contentMargins * 2, 520)
                        visible: root.currentSection !== "hardware-sound-performance" && root.currentSection !== "general-about" && root.currentSection !== "general-system" && root.currentSection !== "appearance-background" && root.currentSection !== "appearance-theme" && root.currentSection !== "desktop-valenz" && root.currentSection !== "desktop-nudge-osd" && root.currentSection !== "desktop-marina" && root.currentSection !== "desktop-window-compositor" && root.currentSection !== "general-accessibility" && root.currentSection !== "applications-defaults" && root.currentSection !== "applications-default-apps" && root.currentSection !== "applications-waydroid" && root.currentSection !== "connectivity-network" && root.currentSection !== "connectivity-bluetooth" && root.currentSection !== "hardware-sound-audio" && root.currentSection !== "hardware-sound-battery" && root.currentSection !== "hardware-sound-displays" && root.currentSection !== "hardware-sound-input" && root.currentSection !== "security-login-greeter" && root.currentSection !== "security-login-lock-screen" && root.currentSection !== "security-login-logout-menu" && root.currentSection !== "security-login-autostart" && root.currentSection !== "security-login-environment-variables" && root.currentSection !== "security-login-flatpak-permissions"
                        emoji: "documentinfo"
                        title: root.sectionTitle(root.currentSection)
                        body: i18n("This settings section is not implemented yet.")
                    }
                }
            }
        }
    }

    Maui.InfoDialog
    {
        id: _resetSettingsDialog
        padding: 0
        spacing: Maui.Style.space.small
        width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
        height: parent ? Math.min(implicitHeight, parent.height - topMargin - bottomMargin) : implicitHeight
        Binding {
            target: _resetSettingsDialog.contentItem
            property: "rightPadding"
            value: Maui.Style.contentMargins + _resetSettingsDialog.contentItem.effectiveScrollBarWidth
        }
        Binding {
            target: _resetSettingsDialog.footer
            property: "padding"
            value: Maui.Style.contentMargins
        }
        title: i18n("Reset settings")
        message: i18n("Restore this module's default settings? The changes will be staged until you save them.")
        standardButtons: Dialog.Discard | Dialog.Cancel
        Component.onCompleted: standardButton(Dialog.Discard).text = i18n("Reset")
        onDiscarded: root.resetCurrentSettings()
        onRejected: root.pendingResetPage = null
    }
}
