import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.mauikit.controls as Maui

Maui.ScrollColumn
{
    id: root
    anchors.fill: parent
    spacing: Maui.Style.space.big

    readonly property var info: waydroidController.state
    readonly property bool available: !!info.status
    readonly property bool showCards: !info.restricted && !info.missing
    readonly property bool recoverable: info.status === "uninitialized" && !!info.managed
                                        && !!info.hasData && !info.image && info.imageBytes === 0
    readonly property bool sessionUnknown: info.status === "unknown"
    readonly property bool stopped: info.status === "stopped"
    // Keep the disabled rows in place until the first complete session snapshot.
    property bool starting: false
    onReadyChanged: if (ready) starting = false
    readonly property bool showInactiveRows: stopped || starting
    readonly property bool showSettingsRows: ready || showInactiveRows
    readonly property bool showCompatibilityRows: !!selectedApp || showInactiveRows
    readonly property bool waitingForDetails: !starting && (!available || sessionUnknown || (activeSession && !ready))
    readonly property bool activeSession: info.status === "running" || info.status === "frozen" || info.status === "freezing"
    readonly property bool ready: activeSession && !!info.apps
    readonly property string loginCommand: autostartController.waydroidCommand
    readonly property int loginIndex: autostartController.commands.indexOf(loginCommand)
    readonly property int controlWidth: Maui.Style.units.gridUnit * 13
    readonly property int spinnerWidth: Maui.Style.units.gridUnit * 7
    readonly property var imageValues: info.managed ? (info.available || info.variants || []).filter(value => value !== "FOSS" && (!info.installed || value !== info.image)) : []
    readonly property var applications: info.apps || []
    readonly property var selectedApp: applications[apps.currentIndex] || null
    property string selectedPackage: ""
    property string pending: ""
    readonly property string operation: waydroidController.action
    property var confirmedArgs: []

    function imageLabel(value) {
        if (value === "GAPPS")
            return "Google Apps (GAPPS)"
        if (value === "FOSS")
            return i18n("Free software (FOSS)")
        return value === "VANILLA" ? "Vanilla" : value
    }

    function narrow(row) {
        return Maui.Handy.isMobile || row.width < Maui.Style.units.gridUnit * 30
    }

    function responsive(control, row) {
        const wideParent = control.parent
        control.parent = Qt.binding(() => root.narrow(row) ? row.contentItem : wideParent)
    }

    function buildDate(timestamp) {
        return new Date(timestamp * 1000).toLocaleDateString(Qt.locale(), Locale.ShortFormat)
    }

    function ask(action, args = []) {
        if (action === "repair")
            repairOffset = maintenanceCard.y - flickable.contentY
        pending = action
        confirmedArgs = args
        confirm.open()
    }

    Timer {
        interval: 5000
        running: root.visible && root.showCards && !waydroidController.busy && !confirm.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: waydroidController.probe()
    }

    // Recovery adds session and settings rows above Maintenance.
    property real repairOffset: 0
    readonly property bool repairingImages: waydroidController.busy && operation === "repair"
    onRepairingImagesChanged: {
        if (requestedButton === "repair")
            repairPosition.enabled = true
    }

    Connections {
        id: repairPosition
        target: root.Window.window
        enabled: false
        function onFrameSwapped() {
            repairPosition.enabled = false
            root.restoreRepairPosition()
        }
    }

    function restoreRepairPosition() {
        const top = flickable.originY
        const bottom = top + flickable.contentHeight - flickable.height
        flickable.contentY = Math.max(top, Math.min(maintenanceCard.y - repairOffset, bottom))
    }

    Connections {
        target: root.flickable
        enabled: root.repairingImages
        function onMovementEnded() {
            root.repairOffset = maintenanceCard.y - root.flickable.contentY
        }
    }

    property string requestedButton: ""
    readonly property string activeButton: waydroidController.busy ? requestedButton : ""

    function request(action, args = [], button = "") {
        requestedButton = button || action
        starting = action === "start"
        waydroidController.request(action, args)
    }

    property var edits: ({})
    property var loginEdit: undefined
    property bool saving: false
    readonly property bool loginChanged: loginEdit !== undefined && loginEdit !== (loginIndex >= 0)
    readonly property bool imageChanged: !!images.selection && images.selection !== info.preferred
    readonly property bool propertiesChanged: Object.keys(edits).length > 0
    readonly property bool saveAvailable: !waydroidController.busy && !saving && available
        && (loginChanged || autostartController.waydroidMigrationPending || imageChanged || propertiesChanged)
        && (!propertiesChanged || (ready && info.status !== "freezing"))
        && (!imageChanged || (info.managed && imageValues.includes(images.selection)))

    function setting(key) {
        return edits[key] ?? info[key] ?? ""
    }

    function stage(key, value) {
        const changes = Object.assign({}, edits)
        const original = info[key] || (key === "suspend" ? "true"
            : ["multi_windows", "reverse_scrolling"].includes(key) ? "false" : "")
        if (value === original || (key.endsWith("_padding") && !Number(value) && !Number(original)))
            delete changes[key]
        else
            changes[key] = value
        edits = changes
    }

    function discardEdits() {
        edits = {}
        loginEdit = undefined
        images.selection = ""
    }

    function reloadSettings() {
        if (waydroidController.busy)
            return
        discardEdits()
        autostartController.reload()
        root.request("read")
    }

    function saveSettings() {
        if (!saveAvailable)
            return false
        if (loginChanged) {
            const ok = loginEdit ? autostartController.addCommand(loginCommand)
                                 : autostartController.removeCommand(loginIndex)
            if (!ok)
                return false
        } else if (autostartController.waydroidMigrationPending && !autostartController.save()) {
            return false
        }
        loginEdit = undefined
        const args = []
        for (const key of Object.keys(edits))
            args.push(key, edits[key])
        if (imageChanged || args.length) {
            saving = true
            if (imageChanged)
                root.request("prefer", [images.selection].concat(args))
            else
                root.request("set", args)
        }
        return true
    }

    Connections {
        target: waydroidController
        function onChanged() {
            if (!waydroidController.busy && waydroidController.error)
                root.starting = false
            if (waydroidController.busy || !root.saving)
                return
            root.saving = false
            if (!waydroidController.error)
                root.discardEdits()
        }
    }

    Maui.InfoDialog {
        id: confirm
        implicitWidth: Maui.Style.units.gridUnit * 22
        width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
        height: parent ? Math.min(implicitHeight, parent.height - topMargin - bottomMargin) : implicitHeight
        padding: 0
        spacing: Maui.Style.space.small

        readonly property var actions: ({
            install: { title: i18n("Install Android Image"), label: i18n("Install") },
            change: { title: i18n("Change Android Image"), label: i18n("Change"), destructive: true },
            upgrade: { title: i18n("Update Android Image"), label: i18n("Update") },
            repair: { title: i18n("Repair Images"), label: i18n("Repair") },
            remove: { title: i18n("Remove Images"), label: i18n("Remove"), destructive: true },
            factory: { title: i18n("Factory Reset"), label: i18n("Reset"), destructive: true },
            reset: { title: i18n("Reset Settings"), label: i18n("Reset"), destructive: true }
        })
        readonly property var operationInfo: actions[root.pending] || actions.install
        title: operationInfo.title
        message: root.pending === "change"
            ? i18n("Replace the system image with %1 for all users? Android apps and data may be lost. Back up your data first.", root.imageLabel(root.confirmedArgs[0] || ""))
            : root.pending === "upgrade" ? i18n("Download and apply Android system and vendor updates for all users?")
            : root.pending === "repair" && root.confirmedArgs.length
                ? i18n("Reinitialize Waydroid with %1? Existing Android apps and data will be kept.", root.imageLabel(root.confirmedArgs[0]))
            : root.pending === "repair" ? i18n("Download both images again for all users? Back up your data first.")
            : root.pending === "remove" ? i18n("Remove both images for all users? Android data will be kept.")
            : root.pending === "factory" ? i18n("Move your Android data to a backup and start with an empty profile?")
            : root.pending === "reset" ? i18n("Restore the default desktop, display and compatibility settings?")
            : i18n("Download and install %1 for all users?", root.imageLabel(root.confirmedArgs[0] || ""))

        template.iconSource: "dialog-warning"
        template.iconSizeHint: 32
        template.iconVisible: true
        template.label2.textFormat: Text.PlainText
        template.label2.wrapMode: Text.Wrap
        template.label2.elide: Text.ElideNone

        Binding {
            target: confirm.template.leftLabels.Layout
            property: "minimumWidth"
            value: 0
        }
        Binding {
            target: confirm.template.label2.Layout
            property: "minimumWidth"
            value: 0
        }
        Binding {
            target: confirm.contentItem
            property: "rightPadding"
            value: Maui.Style.contentMargins + confirm.contentItem.effectiveScrollBarWidth
        }
        Binding {
            target: confirm.footer
            property: "padding"
            value: Maui.Style.contentMargins
        }

        standardButtons: Dialog.Ok | Dialog.Cancel
        Component.onCompleted: {
            const button = standardButton(Dialog.Ok)
            button.text = Qt.binding(() => confirm.operationInfo.label)
            button.Maui.Controls.status = Qt.binding(() => confirm.operationInfo.destructive
                ? Maui.Controls.Negative : Maui.Controls.Positive)
        }
        onAccepted: root.request(root.pending, root.confirmedArgs)
    }

    Maui.SectionHeader {
        Layout.fillWidth: true
        text1: root.info.restricted || root.info.missing ? i18n("Waydroid is unavailable") : i18n("Waydroid")
        text2: root.info.restricted ? i18n("Waydroid requires an installed system running outside a virtual machine.")
             : root.info.missing ? i18n("Install Waydroid to manage Android applications.")
             : i18n("Manage Android images, desktop integration and app compatibility.")
        label2.wrapMode: Text.Wrap
    }

    Button {
        visible: waydroidController.restartNeeded && root.activeSession
        enabled: !waydroidController.busy
        readonly property bool operating: root.activeButton === "applyRestart"
        text: operating ? i18n("Restarting") : i18n("Restart Waydroid to Apply Changes")
        contentItem: ActionOperationLabel { busy: parent.operating }
        onClicked: root.request("restart", [], "applyRestart")
    }

    Rectangle {
        Layout.fillWidth: true
        visible: root.showCards
        enabled: root.available && !waydroidController.busy
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.backgroundColor
        implicitHeight: environment.implicitHeight + Maui.Style.contentMargins * 2

        ColumnLayout {
            id: environment
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            spacing: Maui.Style.space.small

            Maui.SectionHeader {
                Layout.fillWidth: true
                text1: i18n("Android Environment")
                text2: !root.available ? "" : [root.sessionUnknown ? i18n("Unknown") : root.info.status === "running" ? i18n("Running")
                        : root.activeSession ? i18n("Suspended")
                        : root.info.installed ? i18n("Stopped") : i18n("Not initialized"),
                        root.info.version ? i18n("Android %1", root.info.version) : "",
                        root.info.installed ? root.imageLabel(root.info.image) : "", root.info.arch,
                        root.info.installed && root.info.build ? i18n("Android build • %1", root.buildDate(root.info.build)) : ""].filter(Boolean).join(" • ")
                label2.wrapMode: Text.Wrap
            }

            Repeater {
                id: sessionRows
                model: rows.length
                readonly property var rows: [
                    { title: i18n("Session"), description: i18n("Start or stop Android for the current user."),
                      button: root.activeSession ? i18n("Stop") : i18n("Start"), show: !!root.info.installed, allowed: !root.sessionUnknown,
                      action: root.activeSession ? "stop" : "start", working: root.activeSession ? i18n("Stopping") : i18n("Starting") },
                    { title: i18n("Recover Waydroid"), description: i18n("Restart the unresponsive Waydroid container service."),
                      button: i18n("Recover"), show: !!root.info.canRecover, allowed: true, action: "recover", working: i18n("Recovering") },
                    { title: i18n("Restart"), description: i18n("Close running apps and restart Android."),
                      button: i18n("Restart"), show: root.activeSession || root.showInactiveRows, allowed: root.activeSession, action: "restart", working: i18n("Restarting") },
                    { title: i18n("Android Settings"), description: i18n("Manage Android accounts, permissions and applications."),
                      button: i18n("Open"), show: root.activeSession || root.showInactiveRows, allowed: root.activeSession, action: "settings", working: i18n("Opening") }
                ]
                delegate: Maui.SectionItem {
                    id: sessionRow
                    enabled: modelData.allowed
                    required property int index
                    readonly property var modelData: sessionRows.rows[index]
                    Layout.fillWidth: true
                    flat: true
                    visible: modelData.show
                    label1.text: modelData.title
                    label1.elide: Text.ElideRight
                    label2.text: modelData.description
                    label2.wrapMode: Text.Wrap
                    template.content: Button {
                        Component.onCompleted: root.responsive(this, sessionRow)
                        Layout.fillWidth: root.narrow(sessionRow)
                        Layout.maximumWidth: root.narrow(sessionRow) ? Number.POSITIVE_INFINITY : implicitWidth
                        readonly property bool operating: root.activeButton === modelData.action
                        text: operating ? modelData.working : modelData.button
                        contentItem: ActionOperationLabel { busy: parent.operating }
                        onClicked: root.request(modelData.action)
                    }
                }
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        visible: root.showCards
        enabled: root.available
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.backgroundColor
        implicitHeight: imageLayout.implicitHeight + Maui.Style.contentMargins * 2

        ColumnLayout {
            id: imageLayout
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            spacing: Maui.Style.space.small

            Maui.SectionHeader {
                Layout.fillWidth: true
                text1: i18n("Android Image")
                text2: !root.available ? "" : !root.info.managed ? i18n("This image is managed externally.")
                     : root.activeSession ? i18n("Stop Waydroid before changing or updating the image.")
                     : i18n("Manage the Android image for all users.")
                label2.wrapMode: Text.Wrap
            }

            Maui.SectionItem {
                id: checkRow
                enabled: !waydroidController.busy
                Layout.fillWidth: true
                flat: true
                visible: !!root.info.managed
                label1.text: i18n("Check for Images and Updates")
                label1.elide: Text.ElideRight
                label2.text: root.info.update === true ? i18n("An Android update is available.")
                    : i18n("Check which images are available for this architecture.")
                label2.wrapMode: Text.Wrap
                template.content: Button {
                    Component.onCompleted: root.responsive(this, checkRow)
                    Layout.fillWidth: root.narrow(checkRow)
                    Layout.maximumWidth: root.narrow(checkRow) ? Number.POSITIVE_INFINITY : implicitWidth
                    readonly property bool operating: root.activeButton === "check"
                    text: operating ? i18n("Checking") : i18n("Check")
                    contentItem: ActionOperationLabel { busy: parent.operating }
                    onClicked: root.request("check")
                }
            }

            Maui.SectionItem {
                id: buildRow
                Layout.fillWidth: true
                flat: true
                visible: !!root.info.update
                label1.text: i18n("Update")
                label1.elide: Text.ElideRight
                label2.text: [root.info.builds?.[root.info.image] > root.info.build
                              ? i18n("Available build • %1", root.buildDate(root.info.builds[root.info.image])) : "",
                              root.info.vendorUpdate > root.info.vendorBuild ? i18n("Vendor update • %1", root.buildDate(root.info.vendorUpdate)) : ""].filter(Boolean).join(" • ")
                label2.wrapMode: Text.Wrap
                template.content: Button {
                    Component.onCompleted: root.responsive(this, buildRow)
                    Layout.fillWidth: root.narrow(buildRow)
                    Layout.maximumWidth: root.narrow(buildRow) ? Number.POSITIVE_INFINITY : implicitWidth
                    enabled: operating || !waydroidController.busy && !root.sessionUnknown && !root.activeSession
                    readonly property bool operating: waydroidController.busy && root.operation === "upgrade"
                    text: operating ? i18n("Cancel") : i18n("Update")
                    contentItem: ActionOperationLabel { busy: parent.operating }
                    onClicked: operating ? waydroidController.cancel() : root.ask("upgrade", [String(root.info.builds[root.info.image] || 0), String(root.info.vendorUpdate)])
                }
            }

            Maui.SectionItem {
                id: imageRow
                enabled: !waydroidController.busy
                Layout.fillWidth: true
                flat: true
                visible: images.count > 0
                label1.text: i18n("Available Images")
                label1.elide: Text.ElideRight
                label2.text: images.variant === "GAPPS" ? i18n("Includes Google apps and services.")
                    : images.variant === "FOSS" ? i18n("Includes free and open-source applications.")
                    : i18n("Standard Android image without Google apps or services.")
                label2.wrapMode: Text.Wrap
                template.content: ComboBox {
                    Component.onCompleted: root.responsive(this, imageRow)
                    Layout.fillWidth: root.narrow(imageRow)
                    Layout.maximumWidth: root.narrow(imageRow) ? Number.POSITIVE_INFINITY : root.controlWidth
                    Layout.preferredWidth: root.controlWidth
                    id: images
                    property string selection: ""
                    readonly property string variant: root.imageValues[currentIndex] || ""
                    model: root.imageValues.map(value => root.imageLabel(value))
                    currentIndex: root.imageValues.includes(selection) ? root.imageValues.indexOf(selection)
                        : Math.max(0, root.imageValues.indexOf(root.info.preferred))
                    onActivated: selection = variant
                }
            }

            Maui.SectionItem {
                id: installRow
                Layout.fillWidth: true
                flat: true
                visible: !root.recoverable && (!root.info.installed || !!root.info.available) && images.count > 0
                label1.text: root.info.installed ? i18n("Change Image") : i18n("Install Image")
                label1.elide: Text.ElideRight
                label2.text: root.info.builds?.[images.variant] ? i18n("Available build • %1", root.buildDate(root.info.builds[images.variant]))
                    : root.info.installed ? "" : i18n("Download and install the selected Android image for all users.")
                label2.wrapMode: Text.Wrap
                template.content: Button {
                    Component.onCompleted: root.responsive(this, installRow)
                    Layout.fillWidth: root.narrow(installRow)
                    Layout.maximumWidth: root.narrow(installRow) ? Number.POSITIVE_INFINITY : implicitWidth
                    readonly property bool operating: waydroidController.busy && (root.operation === "change" || root.operation === "install")
                    text: operating ? i18n("Cancel") : root.info.installed ? i18n("Change") : i18n("Install")
                    contentItem: ActionOperationLabel { busy: parent.operating }
                    enabled: operating || !waydroidController.busy && !root.sessionUnknown && !root.activeSession && !!images.variant && (!root.info.installed || images.variant !== root.info.image)
                    onClicked: operating ? waydroidController.cancel() : root.ask(root.info.installed ? "change" : "install", [images.variant])
                }
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        visible: root.showCards
        enabled: root.available && !waydroidController.busy
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.backgroundColor
        implicitHeight: desktop.implicitHeight + Maui.Style.contentMargins * 2

        ColumnLayout {
            id: desktop
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            spacing: Maui.Style.space.small

            Maui.SectionHeader {
                Layout.fillWidth: true
                text1: i18n("Desktop Integration")
                text2: root.waitingForDetails ? "" : root.ready ? i18n("Restart Waydroid to apply changes to window behavior.")
                                  : i18n("Start Waydroid to configure Android windows and input.")
                label2.wrapMode: Text.Wrap
            }

            Maui.SectionItem {
                id: loginRow
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Start Waydroid at login")
                label1.elide: Text.ElideRight
                label2.text: i18n("Start Android automatically when you sign in.")
                label2.wrapMode: Text.Wrap
                template.content: Switch {
                    Component.onCompleted: root.responsive(this, loginRow)
                    Layout.fillWidth: root.narrow(loginRow)
                    Layout.maximumWidth: root.narrow(loginRow) ? Number.POSITIVE_INFINITY : implicitWidth
                    enabled: !!root.info.installed && autostartController.available
                    checked: root.loginEdit ?? (root.loginIndex >= 0)
                    onClicked: root.loginEdit = checked
                }
            }
            Repeater {
                model: root.showSettingsRows ? [
                    { key: "multi_windows", title: i18n("Open apps in separate windows"), description: i18n("Give each Android app its own desktop window.") },
                    { key: "suspend", title: i18n("Suspend when idle"), description: i18n("Pause Android when no apps are active.") },
                    { key: "reverse_scrolling", title: i18n("Reverse scrolling"), description: i18n("Invert the scroll direction inside Android apps.") }
                ] : []
                delegate: Maui.SectionItem {
                    id: desktopRow
                    enabled: root.ready
                    required property var modelData
                    Layout.fillWidth: true
                    flat: true
                    label1.text: modelData.title
                    label1.elide: Text.ElideRight
                    label2.text: modelData.description
                    label2.wrapMode: Text.Wrap
                    template.content: Switch {
                        Component.onCompleted: root.responsive(this, desktopRow)
                        Layout.fillWidth: root.narrow(desktopRow)
                        Layout.maximumWidth: root.narrow(desktopRow) ? Number.POSITIVE_INFINITY : implicitWidth
                        checked: root.setting(modelData.key) === "true"
                            || (!root.setting(modelData.key) && modelData.key === "suspend")
                        onClicked: root.stage(modelData.key, String(checked))
                    }
                }
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        visible: root.showCards
        enabled: root.ready && !waydroidController.busy
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.backgroundColor
        implicitHeight: display.implicitHeight + Maui.Style.contentMargins * 2

        ColumnLayout {
            id: display
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            spacing: Maui.Style.space.small

            Maui.SectionHeader {
                Layout.fillWidth: true
                text1: i18n("Display")
                text2: root.waitingForDetails ? "" : root.ready ? i18n("Set the Android display size and padding in pixels. Restart Waydroid after applying changes.")
                                  : i18n("Start Waydroid to configure the display.")
                label2.wrapMode: Text.Wrap
            }

            Maui.SectionItem {
                id: sizeRow
                Layout.fillWidth: true
                flat: true
                visible: root.showSettingsRows
                label1.text: i18n("Automatic size")
                label1.elide: Text.ElideRight
                label2.text: i18n("Match the size of the desktop display.")
                label2.wrapMode: Text.Wrap
                template.content: Switch {
                    Component.onCompleted: root.responsive(this, sizeRow)
                    Layout.fillWidth: root.narrow(sizeRow)
                    Layout.maximumWidth: root.narrow(sizeRow) ? Number.POSITIVE_INFINITY : implicitWidth
                    id: automatic
                    checked: !Number(root.setting("width")) && !Number(root.setting("height"))
                    onClicked: {
                        const useAutomatic = checked
                        root.stage("width", useAutomatic ? "" : String(Screen.width))
                        root.stage("height", useAutomatic ? "" : String(Screen.height))
                    }
                }
            }

            Repeater {
                model: root.showSettingsRows ? [
                    { key: "width", title: i18n("Width"), description: i18n("Set the width of the Android display in pixels.") },
                    { key: "height", title: i18n("Height"), description: i18n("Set the height of the Android display in pixels.") },
                    { key: "width_padding", title: i18n("Horizontal padding"), description: i18n("Reserve space along the sides of the display.") },
                    { key: "height_padding", title: i18n("Vertical padding"), description: i18n("Reserve space above and below the display.") }
                ] : []
                delegate: Maui.SectionItem {
                    id: dimensionRow
                    required property var modelData
                    required property int index
                    visible: index >= 2 || !automatic.checked
                    Layout.fillWidth: true
                    flat: true
                    label1.text: modelData.title
                    label1.elide: Text.ElideRight
                    label2.text: modelData.description
                    label2.wrapMode: Text.Wrap
                    template.content: SpinBox {
                        Component.onCompleted: root.responsive(this, dimensionRow)
                        Layout.fillWidth: root.narrow(dimensionRow)
                        Layout.maximumWidth: root.narrow(dimensionRow) ? Number.POSITIVE_INFINITY : root.spinnerWidth
                        Layout.preferredWidth: root.spinnerWidth
                        editable: true
                        from: index < 2 ? 1 : 0
                        to: 9999
                        onValueModified: root.stage(modelData.key, String(value))
                        value: Number(root.setting(modelData.key)) || (index === 0 ? Screen.width : index === 1 ? Screen.height : 0)
                    }
                }
            }

            Maui.SectionItem {
                id: defaultsRow
                Layout.fillWidth: true
                flat: true
                visible: root.showSettingsRows
                label1.text: i18n("Restore Defaults")
                label1.elide: Text.ElideRight
                label2.text: i18n("Use automatic sizing without extra padding.")
                label2.wrapMode: Text.Wrap
                template.content: Button {
                    Component.onCompleted: root.responsive(this, defaultsRow)
                    Layout.fillWidth: root.narrow(defaultsRow)
                    Layout.maximumWidth: root.narrow(defaultsRow) ? Number.POSITIVE_INFINITY : implicitWidth
                    text: i18n("Reset")
                    onClicked: {
                        for (const key of ["width", "height", "width_padding", "height_padding"])
                            root.stage(key, "")
                    }
                }
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        visible: root.showCards
        enabled: root.ready && !waydroidController.busy
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.backgroundColor
        implicitHeight: compatibility.implicitHeight + Maui.Style.contentMargins * 2

        ColumnLayout {
            id: compatibility
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            spacing: Maui.Style.space.small

            Maui.SectionHeader {
                Layout.fillWidth: true
                text1: i18n("Application Compatibility")
                text2: root.waitingForDetails ? "" : !root.ready ? i18n("Start Waydroid to configure individual applications.")
                     : !root.info.apps.length ? i18n("No applications found.") : i18n("Restart the selected app after changing these options.")
                label2.wrapMode: Text.Wrap
            }

            Maui.SectionItem {
                id: appRow
                Layout.fillWidth: true
                flat: true
                visible: apps.count > 0 || root.showInactiveRows
                imageSource: root.selectedApp?.icon || ""
                iconSizeHint: Maui.Style.iconSizes.medium
                label1.text: i18n("Application")
                label1.elide: Text.ElideRight
                label2.text: root.selectedApp?.package || ""
                label2.wrapMode: Text.Wrap
                template.content: ComboBox {
                    Component.onCompleted: root.responsive(this, appRow)
                    Layout.fillWidth: root.narrow(appRow)
                    Layout.maximumWidth: root.narrow(appRow) ? Number.POSITIVE_INFINITY : root.controlWidth
                    Layout.preferredWidth: root.controlWidth
                    id: apps
                    popupScrollBar: true
                    model: root.applications.map(app => app.name)
                    currentIndex: Math.max(0, root.applications.findIndex(app => app.package === root.selectedPackage))
                    onActivated: root.selectedPackage = root.applications[currentIndex].package
                }
            }

            Repeater {
                model: root.showCompatibilityRows ? [
                    { key: "fake_touch", title: i18n("Simulate touch input"), description: i18n("Treat mouse clicks as screen taps.") },
                    { key: "fake_wifi", title: i18n("Report a Wi-Fi connection"), description: i18n("Let this app detect a Wi-Fi connection.") }
                ] : []
                delegate: Maui.SectionItem {
                    id: compatibilityRow
                    required property var modelData
                    readonly property string appId: root.selectedApp?.package || ""
                    readonly property var entries: (root.setting(modelData.key) || "").split(",").filter(Boolean)
                    readonly property bool inherited: entries.some(entry =>
                        entry.includes("*") && new RegExp("^" + entry.split("*").map(part => part.split(".").join("\\.")).join(".*") + "$").test(appId))
                    readonly property bool listed: entries.includes(appId)
                    readonly property string nextValue: (listed ? entries.filter(entry => entry !== appId) : entries.concat(appId)).join(",")
                    Layout.fillWidth: true
                    flat: true
                    label1.text: modelData.title
                    label1.elide: Text.ElideRight
                    label2.text: inherited ? i18n("Enabled by an existing wildcard rule.")
                        : nextValue.length > 91 ? i18n("Android’s property length limit has been reached.")
                        : modelData.description
                    label2.wrapMode: Text.Wrap
                    template.content: Switch {
                        Component.onCompleted: root.responsive(this, compatibilityRow)
                        Layout.fillWidth: root.narrow(compatibilityRow)
                        Layout.maximumWidth: root.narrow(compatibilityRow) ? Number.POSITIVE_INFINITY : implicitWidth
                        checked: listed || inherited
                        enabled: !inherited && nextValue.length <= 91
                        onClicked: root.stage(modelData.key, nextValue)
                    }
                }
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        visible: root.showCards
        enabled: root.available && !waydroidController.busy
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.backgroundColor
        implicitHeight: storageLayout.implicitHeight + Maui.Style.contentMargins * 2

        ColumnLayout {
            id: storageLayout
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            spacing: Maui.Style.space.small

            Maui.SectionHeader {
                Layout.fillWidth: true
                text1: i18n("Storage")
                text2: root.info.partial ? i18n("Only accessible Android files are counted.") : ""
                label2.wrapMode: Text.Wrap
            }

            Maui.SectionItem {
                id: imageBytesRow
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Android images")
                label1.elide: Text.ElideRight
                label2.text: root.info.imageBytes === undefined ? "" : Qt.locale().formattedDataSize(root.info.imageBytes)
                label2.wrapMode: Text.Wrap
            }

            Maui.SectionItem {
                id: dataBytesRow
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Apps and data")
                label1.elide: Text.ElideRight
                label2.text: root.info.dataBytes === undefined ? "" : Qt.locale().formattedDataSize(root.info.dataBytes)
                label2.wrapMode: Text.Wrap
            }

            Maui.SectionItem {
                id: freeBytesRow
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Available space")
                label1.elide: Text.ElideRight
                label2.text: root.info.freeBytes === undefined ? "" : Qt.locale().formattedDataSize(root.info.freeBytes)
                label2.wrapMode: Text.Wrap
            }

            Maui.SectionItem {
                id: storageRow
                Layout.fillWidth: true
                flat: true
                visible: root.activeSession || root.showInactiveRows
                enabled: root.activeSession
                label1.text: i18n("Android Storage Settings")
                label1.elide: Text.ElideRight
                label2.text: i18n("View storage usage by application.")
                label2.wrapMode: Text.Wrap
                template.content: Button {
                    Component.onCompleted: root.responsive(this, storageRow)
                    Layout.fillWidth: root.narrow(storageRow)
                    Layout.maximumWidth: root.narrow(storageRow) ? Number.POSITIVE_INFINITY : implicitWidth
                    readonly property bool operating: root.activeButton === "storage"
                    text: operating ? i18n("Opening") : i18n("Open")
                    contentItem: ActionOperationLabel { busy: parent.operating }
                    onClicked: root.request("storage")
                }
            }
        }
    }

    Rectangle {
        id: maintenanceCard
        Layout.fillWidth: true
        visible: root.showCards
        enabled: root.available
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.backgroundColor
        implicitHeight: maintenanceLayout.implicitHeight + Maui.Style.contentMargins * 2

        ColumnLayout {
            id: maintenanceLayout
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            spacing: Maui.Style.space.small

            Maui.SectionHeader {
                Layout.fillWidth: true
                text1: i18n("Maintenance")
                text2: root.activeSession ? i18n("Stop Waydroid before repairing, removing or resetting Android.")
                                          : i18n("Back up your Android data before making changes.")
                label2.wrapMode: Text.Wrap
            }

            Repeater {
                id: maintenanceRows
                model: rows.length
                readonly property var rows: [
                    { title: i18n("Repair Images"), description: root.recoverable
                          ? i18n("Restore the missing Waydroid images and keep your Android apps and data.")
                          : i18n("Download the system and vendor images again."),
                      button: i18n("Repair"), show: root.recoverable || (!!root.info.managed && !!root.info.image),
                      allowed: !root.sessionUnknown && !root.activeSession,
                      action: "repair", working: i18n("Repairing") },
                    { title: i18n("Reset Settings"), description: i18n("Restore desktop, display and compatibility defaults."),
                      button: i18n("Reset"), show: true, allowed: root.ready, action: "reset", working: i18n("Resetting") },
                    { title: i18n("Factory Reset"), description: i18n("Back up your data and create an empty Android profile."),
                      button: i18n("Reset"), destructive: true, show: true, allowed: root.info.status === "stopped" && !!root.info.hasData,
                      action: "factory", working: i18n("Resetting") },
                    { title: i18n("Remove Images"), description: i18n("Remove the system and vendor images but keep Android data."),
                      button: i18n("Remove"), destructive: true, show: !!root.info.managed && !!root.info.image, allowed: !root.sessionUnknown && !root.activeSession,
                      action: "remove", working: i18n("Removing") },
                    { title: i18n("Export Diagnostics"), description: i18n("Save a report with session and image information."),
                      button: i18n("Export"), show: true, allowed: true, action: "export", working: i18n("Exporting") }
                ]
                delegate: Maui.SectionItem {
                    id: maintenanceRow
                    readonly property bool repairing: waydroidController.busy && root.operation === "repair" && modelData.action === "repair"
                    enabled: repairing || (!waydroidController.busy && modelData.allowed)
                    required property int index
                    readonly property var modelData: maintenanceRows.rows[index]
                    Layout.fillWidth: true
                    flat: true
                    visible: modelData.show
                    label1.text: modelData.title
                    label1.elide: Text.ElideRight
                    label2.text: modelData.description
                    label2.wrapMode: Text.Wrap
                    template.content: Button {
                        Maui.Controls.status: modelData.destructive ? Maui.Controls.Negative : Maui.Controls.Normal
                        Component.onCompleted: root.responsive(this, maintenanceRow)
                        Layout.fillWidth: root.narrow(maintenanceRow)
                        Layout.maximumWidth: root.narrow(maintenanceRow) ? Number.POSITIVE_INFINITY : implicitWidth
                        readonly property bool operating: maintenanceRow.repairing || root.activeButton === modelData.action
                        text: maintenanceRow.repairing ? i18n("Cancel") : operating ? modelData.working : modelData.button
                        contentItem: ActionOperationLabel { busy: parent.operating }
                        onClicked: {
                            if (maintenanceRow.repairing)
                                waydroidController.cancel()
                            else if (modelData.action === "export")
                                root.request(modelData.action)
                            else if (modelData.action === "repair" && root.recoverable)
                                root.ask("repair", [images.variant])
                            else
                                root.ask(modelData.action)
                        }
                    }
                }
            }
        }
    }
}
