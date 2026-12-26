import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import org.mauikit.controls as Maui
import org.mauikit.filebrowsing as FB

Maui.ScrollColumn
{
    id: root
    readonly property var info: (typeof hyprlandInfo !== "undefined" && hyprlandInfo) ? hyprlandInfo : null
    readonly property var inputMethods: (typeof inputMethodsController !== "undefined") ? inputMethodsController : null
    readonly property var filteredInputMethods: {
        let methods = []
        const query = _inputMethodSearch.text.trim().toLowerCase()
        if (inputMethods)
            for (const method of inputMethods.allMethods)
                if (method.id.startsWith("keyboard-") === _inputMethodsDialog.keyboardLayoutsOnly && (!query ||
                    [method.name, method.nativeName, method.language, method.shortLabel].join(" ").toLowerCase().includes(query)))
                    methods.push(method)
        return methods
    }

    readonly property var inputMethodOptions: {
        let result = []
        if (!inputMethods) return result
        const globalOptions = {
            "Behavior/ShareInputState": {
                name: i18n("Input state"), help: i18n("Share the active input method.")
            },
            "Behavior/PreeditEnabledByDefault": {
                name: i18n("Composition preview"), help: i18n("Show text while composing.")
            },
            "Behavior/DefaultPageSize": {
                name: i18n("Candidates per page"), help: i18n("Number of suggestions shown at once.")
            }
        }
        const chineseOptions = {
            "ShuangpinProfile": {
                name: i18n("Shuangpin profile"), help: i18n("Choose the key mapping used for Shuangpin.")
            },
            "PageSize": {
                name: i18n("Candidates per page"), help: i18n("Number of suggestions shown at once.")
            },
            "SpellEnabled": {
                name: i18n("English suggestions"), help: i18n("Include English words in suggestions.")
            },
            "SymbolsEnabled": {
                name: i18n("Symbol suggestions"), help: i18n("Include symbols in suggestions.")
            },
            "PreeditMode": {
                name: i18n("Composition preview"), help: i18n("Choose what appears while composing.")
            },
            "Prediction": {
                name: i18n("Prediction"), help: i18n("Suggest words from previous input.")
            },
            "Learning": {
                name: i18n("Learning"), help: i18n("Remember words you select.")
            }
        }
        const mozcOptions = {
            "InitialMode": {
                name: i18n("Initial mode"), help: i18n("Input mode used when Mozc starts.")
            },
            "InputState": {
                name: i18n("Input state"), help: i18n("Share the active input method.")
            },
            "Vertical": {
                name: i18n("Vertical candidates"), help: i18n("Arrange suggestions in a vertical list.")
            },
            "ExpandMode": {
                name: i18n("Usage details"), help: i18n("Choose when to expand candidate details.")
            },
            "PreeditCursorPositionAtBeginning": {
                name: i18n("Composition cursor"), help: i18n("Keep the cursor at the start of the composition.")
            }
        }
        const engine = _inputOptionsDialog.targetId
        const chineseEngine = engine === "pinyin" || engine === "shuangpin"
        for (const option of inputMethods.options)
        {
            if (option.kind === "Key" || option.kind === "List|Key") continue
            if (engine === "mozc" && ["ConfigTool", "Dictionary Tool", "Add Word", "About Mozc"].includes(option.path)) continue
            if (chineseEngine)
            {
                if (!chineseOptions[option.path] || (option.path === "ShuangpinProfile" && engine !== "shuangpin")) continue
                result.push(Object.assign({}, option, chineseOptions[option.path]))
            }
            else if (engine.length)
                result.push(engine === "mozc" && mozcOptions[option.path]
                    ? Object.assign({}, option, mozcOptions[option.path]) : option)
            else if (globalOptions[option.path])
            {
                let compact = Object.assign({}, option, globalOptions[option.path])
                if (option.path === "Behavior/ShareInputState")
                    compact.choices = option.choices.map(choice => ({
                        value: choice.value,
                        label: choice.value === "All" ? i18n("All applications")
                            : choice.value === "Program" ? i18n("Same application") : i18n("Separate")
                    }))
                result.push(compact)
            }
        }
        return result
    }

    function openInputMethodConfiguration(id, name)
    {
        if (!inputMethods) return
        _inputOptionsDialog.targetId = id
        _inputOptionsDialog.title = name
        inputMethods.configure(id)
        _inputOptionsDialog.open()
    }
    readonly property int controlWidth: Maui.Style.units.gridUnit * 13
    readonly property int textFieldWidth: Maui.Style.units.gridUnit * 13
    readonly property int spinBoxWidth: Maui.Style.units.gridUnit * 7
    property int inputItemType: 0
    property int editingKeybindIndex: -1
    property int editingDeviceIndex: -1
    property int pendingKeybindIndex: -1
    property int pendingDeviceIndex: -1
    property string recordedKey: ""
    property string editingKeybindOptions: ""
    property string editingKeybindExpression: ""
    property string editingKeybindAction: ""
    property string editingKeybindCommand: ""
    property string editingDeviceName: ""
    property real editingDeviceSensitivity: 0.0
    property var inputItemTypeLabels: [i18n("Keybind"), i18n("Device")]
    property var followMouseLabels: [i18n("Disabled"), i18n("Hover"), i18n("Click"), i18n("Button")]
    property var followMouseValues: [0, 1, 2, 3]
    property var gestureFingerLabels: [i18n("Three fingers"), i18n("Four fingers")]
    property var gestureFingerValues: [3, 4]
    property var moveGestureFingerLabels: [i18n("Three fingers"), i18n("Four fingers"), i18n("Five fingers")]
    property var moveGestureFingerValues: [3, 4, 5]
    property var keyboardLayouts: ["us", "gb", "de", "fr", "es", "it", "pt", "br", "ru", "ua", "pl", "cz", "sk", "hu", "tr", "se", "no", "dk", "fi", "nl", "be", "ch", "at", "jp", "kr", "il", "ara", "latam"]
    property var keyboardLayoutLabels: [
        i18n("English (US)"),
        i18n("English (UK)"),
        i18n("German"),
        i18n("French"),
        i18n("Spanish"),
        i18n("Italian"),
        i18n("Portuguese"),
        i18n("Portuguese (Brazil)"),
        i18n("Russian"),
        i18n("Ukrainian"),
        i18n("Polish"),
        i18n("Czech"),
        i18n("Slovak"),
        i18n("Hungarian"),
        i18n("Turkish"),
        i18n("Swedish"),
        i18n("Norwegian"),
        i18n("Danish"),
        i18n("Finnish"),
        i18n("Dutch"),
        i18n("Belgian"),
        i18n("German (Switzerland)"),
        i18n("German (Austria)"),
        i18n("Japanese"),
        i18n("Korean"),
        i18n("Hebrew"),
        i18n("Arabic"),
        i18n("Spanish (Latin America)")
    ]

    function responsive(control)
    {
        control.responsiveSectionItem = control.parent.parent.parent.parent
        control.wideParent = control.parent
        control.updateResponsiveParent()
    }

    function indexForValue(model, value)
    {
        for (let i = 0; i < model.length; ++i)
            if (model[i] === value) return i
        return 0
    }

    function reloadSettings()
    {
        if (info) info.reload()
        if (inputMethods)
        {
            inputMethods.refresh()
            if (_inputOptionsDialog.visible) inputMethods.configure(inputMethods.configurationId)
        }
    }
    function saveSettings() { return info ? info.save() : false }

    function clearInputEditor()
    {
        inputItemType = 0
        editingKeybindIndex = -1
        editingDeviceIndex = -1
        pendingKeybindIndex = -1
        pendingDeviceIndex = -1
        editingKeybindOptions = ""
        editingKeybindExpression = ""
        editingKeybindAction = ""
        editingKeybindCommand = ""
        editingDeviceName = ""
        editingDeviceSensitivity = 0.0
        recordedKey = ""
        _keyField.text = ""
        _commandField.text = ""
    }

    function addInputItem()
    {
        clearInputEditor()
        _deviceNameField.text = ""
        _deviceSensitivitySpinBox.value = 0
        _inputDialog.open()
    }

    function addKeybind() { addInputItem() }

    function editKeybind(index, binding)
    {
        inputItemType = 0
        editingKeybindIndex = index
        editingDeviceIndex = -1
        recordedKey = binding.key || ""
        editingKeybindOptions = binding.options || ""
        editingKeybindExpression = binding.keyExpression || ""
        editingKeybindAction = binding.action || ""
        editingKeybindCommand = binding.command || ""
        _keyField.text = recordedKey
        _commandField.text = binding.command || binding.action || ""
        _inputDialog.open()
    }

    function editDevice(index, device)
    {
        inputItemType = 1
        editingKeybindIndex = -1
        editingDeviceIndex = index
        editingDeviceName = device.name || ""
        editingDeviceSensitivity = Number(device.sensitivity || 0)
        _deviceNameField.text = editingDeviceName
        _deviceSensitivitySpinBox.value = Math.round(editingDeviceSensitivity * 10)
        _inputDialog.open()
    }

    function applyInputItem()
    {
        if (!info) return
        if (inputItemType === 1)
        {
            if (!_deviceNameField.text.trim().length) return
            const updatedDevice = editingDeviceIndex >= 0
                ? info.updateDevice(editingDeviceIndex, _deviceNameField.text, _deviceSensitivitySpinBox.value / 10)
                : info.addDevice(_deviceNameField.text, _deviceSensitivitySpinBox.value / 10)
            if (updatedDevice) _inputDialog.close()
            return
        }

        if (!_keyField.text.trim().length || !_commandField.text.trim().length) return
        const preservedKey = editingKeybindIndex >= 0 && _keyField.text === recordedKey ? editingKeybindExpression : ""
        const preservedAction = editingKeybindIndex >= 0 && _commandField.text === editingKeybindCommand ? editingKeybindAction : ""
        const updated = editingKeybindIndex >= 0
            ? info.updateKeybind(editingKeybindIndex, _keyField.text, _commandField.text, editingKeybindOptions, preservedKey, preservedAction)
            : info.addKeybind(_keyField.text, _commandField.text)
        if (updated) _inputDialog.close()
    }

    function removeKeybind(index) { removeInputItem(0, index) }

    function removeInputItem(type, index)
    {
        inputItemType = type
        pendingKeybindIndex = type === 0 ? index : -1
        pendingDeviceIndex = type === 1 ? index : -1
        _removeInputDialog.open()
    }

    function keyName(key, text)
    {
        if (key >= Qt.Key_A && key <= Qt.Key_Z) return String.fromCharCode(key)
        if (key >= Qt.Key_0 && key <= Qt.Key_9) return String.fromCharCode(key)
        switch (key)
        {
        case Qt.Key_Left: return "left"
        case Qt.Key_Right: return "right"
        case Qt.Key_Up: return "up"
        case Qt.Key_Down: return "down"
        case Qt.Key_PageUp: return "pageup"
        case Qt.Key_PageDown: return "pagedown"
        case Qt.Key_Home: return "home"
        case Qt.Key_End: return "end"
        case Qt.Key_Insert: return "insert"
        case Qt.Key_Delete: return "delete"
        case Qt.Key_Backspace: return "backspace"
        case Qt.Key_Tab: return "tab"
        case Qt.Key_Return: return "Return"
        case Qt.Key_Enter: return "Enter"
        case Qt.Key_Escape: return "Escape"
        case Qt.Key_Space: return "space"
        case Qt.Key_Print: return "Print"
        case Qt.Key_F1: return "F1"
        case Qt.Key_F2: return "F2"
        case Qt.Key_F3: return "F3"
        case Qt.Key_F4: return "F4"
        case Qt.Key_F5: return "F5"
        case Qt.Key_F6: return "F6"
        case Qt.Key_F7: return "F7"
        case Qt.Key_F8: return "F8"
        case Qt.Key_F9: return "F9"
        case Qt.Key_F10: return "F10"
        case Qt.Key_F11: return "F11"
        case Qt.Key_F12: return "F12"
        default: return text && text.length ? text.toUpperCase() : ""
        }
    }

    function captureKey(event)
    {
        if (event.isAutoRepeat) return
        if (event.key === Qt.Key_Control || event.key === Qt.Key_Shift || event.key === Qt.Key_Alt || event.key === Qt.Key_Meta) return
        let modifiers = []
        if (event.modifiers & Qt.MetaModifier) modifiers.push("SUPER")
        if (event.modifiers & Qt.ControlModifier) modifiers.push("CTRL")
        if (event.modifiers & Qt.AltModifier) modifiers.push("ALT")
        if (event.modifiers & Qt.ShiftModifier) modifiers.push("SHIFT")
        const name = keyName(event.key, event.text)
        if (!name.length) return
        recordedKey = modifiers.length ? modifiers.join(" + ") + " + " + name : name
        editingKeybindExpression = ""
        _keyField.text = recordedKey
        event.accepted = true
    }

    anchors.fill: parent
    spacing: Maui.Style.space.big

    Maui.SectionHeader
    {
        Layout.fillWidth: true
        text1: i18n("Input Devices")
        text2: !root.info || !root.info.available ? i18n("The Hyprland Lua configuration is not available.") : i18n("Configure keyboard, pointer, touchpad, and compositor shortcuts.")
        label2.wrapMode: Text.Wrap
    }

    Rectangle
    {
        Layout.fillWidth: true
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.backgroundColor
        border.width: 1
        implicitHeight: _inputMethodLayout.implicitHeight + Maui.Style.contentMargins * 2

        ColumnLayout
        {
            id: _inputMethodLayout
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            spacing: Maui.Style.space.small

            Maui.SectionHeader
            {
                Layout.fillWidth: true
                text1: i18n("Input Methods")
                text2: i18n("Manage input method groups, languages, and settings.")
                label2.wrapMode: Text.Wrap
            }
            Maui.FlexSectionItem
            {
                Layout.fillWidth: true
                flat: true
                visible: !root.inputMethods || !root.inputMethods.available || root.inputMethods.error.length > 0
                label1.text: i18n("Status")
                label2.text: root.inputMethods && root.inputMethods.error.length ? root.inputMethods.error : i18n("Input methods unavailable")
                label2.wrapMode: Text.Wrap
            }
            Maui.FlexSectionItem
            {
                Layout.fillWidth: true
                flat: true
                enabled: root.inputMethods && root.inputMethods.available && !root.inputMethods.busy
                label1.text: i18n("Group")
                label2.text: i18n("Choose the active input method group.")
                label2.wrapMode: Text.Wrap
                ComboBox
                {
                    popupScrollBar: true
                    model: root.inputMethods ? root.inputMethods.groups : []
                    currentIndex: root.inputMethods ? root.inputMethods.groups.indexOf(root.inputMethods.group) : -1
                    Layout.preferredWidth: root.controlWidth
                    Layout.maximumWidth: root.controlWidth
                    onActivated: root.inputMethods.selectGroup(currentText)
                }
                ToolSeparator { topPadding: 10; bottomPadding: 10 }
                ToolButton
                {
                    icon.name: "configure"
                    display: ToolButton.IconOnly
                    Accessible.name: i18n("Edit group")
                    enabled: root.inputMethods && root.inputMethods.group.length > 0
                    onClicked: {
                        _inputGroupDialog.originalGroup = root.inputMethods.group
                        _inputGroupName.text = root.inputMethods.group
                        _inputGroupDialog.open()
                    }
                }
                ToolButton
                {
                    icon.name: "list-add"
                    display: ToolButton.IconOnly
                    Accessible.name: i18n("Add group")
                    onClicked: {
                        _inputGroupDialog.originalGroup = ""
                        _inputGroupName.clear()
                        _inputGroupDialog.open()
                    }
                }
            }
            Maui.FlexSectionItem
            {
                Layout.fillWidth: true
                flat: true
                enabled: root.inputMethods && root.inputMethods.available && !root.inputMethods.busy
                label1.text: i18n("Input Methods")
                label2.text: i18n("Enabled: %1", root.inputMethods ? root.inputMethods.methods.length : 0)
                label2.wrapMode: Text.Wrap
                Button
                {
                    text: i18n("Manage")
                    Accessible.name: i18n("Manage")
                    onClicked: {
                        _inputMethodsDialog.keyboardLayoutsOnly = false
                        _inputMethodSearch.clear()
                        root.inputMethods.refresh()
                        _inputMethodsDialog.open()
                    }
                }
            }
            Maui.FlexSectionItem
            {
                Layout.fillWidth: true
                flat: true
                enabled: root.inputMethods && root.inputMethods.available && !root.inputMethods.busy
                label1.text: i18n("Global settings")
                label2.text: i18n("Configure input method behavior.")
                label2.wrapMode: Text.Wrap
                Button
                {
                    text: i18n("Configure")
                    Accessible.name: i18n("Configure")
                    onClicked: root.openInputMethodConfiguration("", i18n("Global settings"))
                }
            }
        }
    }

    Rectangle
    {
        Layout.fillWidth: true
        enabled: root.info ? root.info.available : false
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.backgroundColor
        border.width: 1
        implicitHeight: _keyboardLayout.implicitHeight + Maui.Style.contentMargins * 2
        ColumnLayout
        {
            id: _keyboardLayout
            anchors.fill: parent; anchors.margins: Maui.Style.contentMargins; spacing: Maui.Style.space.small
            Maui.SectionHeader { Layout.fillWidth: true; text1: i18n("Keyboard"); text2: i18n("Choose the keyboard layout and XKB options used by Hyprland."); label2.wrapMode: Text.Wrap }
            Maui.SectionItem
            {
                Layout.fillWidth: true; flat: true
                label1.text: i18n("Layout"); label1.elide: Text.ElideRight
                label2.text: i18n("Choose an XKB layout code; this is not a locale or UTF-8 value."); label2.wrapMode: Text.Wrap
                template.content: ComboBox
                {
                    popupScrollBar: true
                    property Item wideParent; property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)
                    function updateResponsiveParent() { if (wideParent && responsiveSectionItem) parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent }
                    onResponsiveNarrowChanged: updateResponsiveParent(); Component.onCompleted: root.responsive(this)
                    editable: false; model: root.keyboardLayoutLabels
                    currentIndex: root.indexForValue(root.keyboardLayouts, root.info ? root.info.keyboardLayout : "us")
                    Layout.fillWidth: responsiveNarrow; Layout.minimumWidth: responsiveNarrow ? 0 : -1; Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : root.controlWidth; Layout.preferredWidth: root.controlWidth
                    onActivated: if (root.info) root.info.keyboardLayout = root.keyboardLayouts[currentIndex]
                }
            }
            Maui.SectionItem
            {
                Layout.fillWidth: true; flat: true
                label1.text: i18n("Variant"); label1.elide: Text.ElideRight; label2.text: i18n("Optional XKB variant, for example dvorak."); label2.wrapMode: Text.Wrap
                template.content: TextField
                {
                    property Item wideParent
                    property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)

                    function updateResponsiveParent()
                    {
                        if (!wideParent || !responsiveSectionItem)
                            return

                        parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent
                    }

                    onResponsiveNarrowChanged: updateResponsiveParent()

                    Component.onCompleted:
                    {
                        const originalParent = parent
                        responsiveSectionItem = originalParent.parent.parent.parent
                        wideParent = originalParent
                        updateResponsiveParent()
                    }
                    Layout.fillWidth: responsiveNarrow
                    Layout.minimumWidth: responsiveNarrow ? 0 : -1
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : root.textFieldWidth
                    Layout.preferredWidth: root.textFieldWidth
                    placeholderText: i18n("Default"); text: root.info ? root.info.keyboardVariant : ""; onEditingFinished: if (root.info) root.info.keyboardVariant = text
                }

            }
            Maui.SectionItem
            {
                Layout.fillWidth: true; flat: true
                label1.text: i18n("Options"); label1.elide: Text.ElideRight; label2.text: i18n("Comma-separated XKB options, if required."); label2.wrapMode: Text.Wrap
                template.content: TextField
                {
                    property Item wideParent
                    property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)

                    function updateResponsiveParent()
                    {
                        if (!wideParent || !responsiveSectionItem)
                            return

                        parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent
                    }

                    onResponsiveNarrowChanged: updateResponsiveParent()

                    Component.onCompleted:
                    {
                        const originalParent = parent
                        responsiveSectionItem = originalParent.parent.parent.parent
                        wideParent = originalParent
                        updateResponsiveParent()
                    }
                    Layout.fillWidth: responsiveNarrow
                    Layout.minimumWidth: responsiveNarrow ? 0 : -1
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : root.textFieldWidth
                    Layout.preferredWidth: root.textFieldWidth
                    placeholderText: i18n("grp:alt_shift_toggle"); text: root.info ? root.info.keyboardOptions : ""; onEditingFinished: if (root.info) root.info.keyboardOptions = text
                }

            }
            Maui.SectionItem
            {
                Layout.fillWidth: true; flat: true
                label1.text: i18n("Model"); label1.elide: Text.ElideRight; label2.text: i18n("Optional XKB keyboard model."); label2.wrapMode: Text.Wrap
                template.content: TextField
                {
                    property Item wideParent
                    property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)

                    function updateResponsiveParent()
                    {
                        if (!wideParent || !responsiveSectionItem)
                            return

                        parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent
                    }

                    onResponsiveNarrowChanged: updateResponsiveParent()

                    Component.onCompleted:
                    {
                        const originalParent = parent
                        responsiveSectionItem = originalParent.parent.parent.parent
                        wideParent = originalParent
                        updateResponsiveParent()
                    }
                    Layout.fillWidth: responsiveNarrow
                    Layout.minimumWidth: responsiveNarrow ? 0 : -1
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : root.textFieldWidth
                    Layout.preferredWidth: root.textFieldWidth
                    placeholderText: i18n("Default"); text: root.info ? root.info.keyboardModel : ""; onEditingFinished: if (root.info) root.info.keyboardModel = text
                }

            }
            Maui.SectionItem
            {
                Layout.fillWidth: true; flat: true
                label1.text: i18n("Rules"); label1.elide: Text.ElideRight; label2.text: i18n("Optional XKB ruleset name."); label2.wrapMode: Text.Wrap
                template.content: TextField
                {
                    property Item wideParent
                    property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)

                    function updateResponsiveParent()
                    {
                        if (!wideParent || !responsiveSectionItem)
                            return

                        parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent
                    }

                    onResponsiveNarrowChanged: updateResponsiveParent()

                    Component.onCompleted:
                    {
                        const originalParent = parent
                        responsiveSectionItem = originalParent.parent.parent.parent
                        wideParent = originalParent
                        updateResponsiveParent()
                    }
                    Layout.fillWidth: responsiveNarrow
                    Layout.minimumWidth: responsiveNarrow ? 0 : -1
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : root.textFieldWidth
                    Layout.preferredWidth: root.textFieldWidth
                    placeholderText: i18n("Default"); text: root.info ? root.info.keyboardRules : ""; onEditingFinished: if (root.info) root.info.keyboardRules = text
                }

            }
        }
    }

    Rectangle
    {
        Layout.fillWidth: true
        enabled: root.info ? root.info.available : false
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.backgroundColor
        border.width: 1
        implicitHeight: _pointerLayout.implicitHeight + Maui.Style.contentMargins * 2
        ColumnLayout
        {
            id: _pointerLayout
            anchors.fill: parent; anchors.margins: Maui.Style.contentMargins; spacing: Maui.Style.space.small
            Maui.SectionHeader { Layout.fillWidth: true; text1: i18n("Pointer and Touchpad"); text2: i18n("Control pointer focus behavior, sensitivity, and touchpad scrolling."); label2.wrapMode: Text.Wrap }
            Maui.SectionItem
            {
                Layout.fillWidth: true; flat: true
                label1.text: i18n("Focus follows pointer"); label1.elide: Text.ElideRight; label2.text: i18n("Choose when pointer movement changes the focused window."); label2.wrapMode: Text.Wrap
                template.content: ComboBox
                {
                    property Item wideParent; property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)
                    function updateResponsiveParent() { if (wideParent && responsiveSectionItem) parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent }
                    onResponsiveNarrowChanged: updateResponsiveParent(); Component.onCompleted: root.responsive(this)
                    model: root.followMouseLabels; currentIndex: root.info ? root.indexForValue(root.followMouseValues, root.info.followMouse) : 1
                    Layout.fillWidth: responsiveNarrow; Layout.minimumWidth: responsiveNarrow ? 0 : -1; Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : root.controlWidth; Layout.preferredWidth: root.controlWidth
                    onActivated: if (root.info) root.info.followMouse = root.followMouseValues[currentIndex]
                }
            }
            Maui.SectionItem
            {
                Layout.fillWidth: true; flat: true
                label1.text: i18n("Pointer sensitivity"); label1.elide: Text.ElideRight; label2.text: i18n("Adjust pointer sensitivity from -1.0 to 1.0."); label2.wrapMode: Text.Wrap
                template.content: SpinBox
                {
                    property Item wideParent; property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)
                    function updateResponsiveParent() { if (wideParent && responsiveSectionItem) parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent }
                    onResponsiveNarrowChanged: updateResponsiveParent(); Component.onCompleted: root.responsive(this)
                    from: -10; to: 10; stepSize: 1; value: root.info ? Math.round(root.info.pointerSensitivity * 10) : 0
                    textFromValue: function(value) { return (value / 10).toFixed(1) }; valueFromText: function(text) { return Math.round(Number(text) * 10) }
                    Layout.fillWidth: responsiveNarrow; Layout.minimumWidth: responsiveNarrow ? 0 : -1; Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : root.spinBoxWidth; Layout.preferredWidth: root.spinBoxWidth
                    onValueModified: if (root.info) root.info.pointerSensitivity = value / 10
                }
            }
            Maui.SectionItem
            {
                Layout.fillWidth: true; flat: true
                label1.text: i18n("Natural scrolling"); label1.elide: Text.ElideRight; label2.text: i18n("Reverse the touchpad scrolling direction."); label2.wrapMode: Text.Wrap
                template.content: Switch
                {
                    property Item wideParent; property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)
                    function updateResponsiveParent() { if (wideParent && responsiveSectionItem) parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent }
                    onResponsiveNarrowChanged: updateResponsiveParent(); Component.onCompleted: root.responsive(this)
                    checked: root.info ? root.info.naturalScroll : false; Layout.fillWidth: responsiveNarrow; Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : implicitWidth
                    onToggled: if (root.info) root.info.naturalScroll = checked
                }
            }
        }
    }

    Rectangle
    {
        Layout.fillWidth: true
        enabled: root.info ? root.info.available : false
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.backgroundColor
        border.width: 1
        implicitHeight: _gestureLayout.implicitHeight + Maui.Style.contentMargins * 2
        ColumnLayout
        {
            id: _gestureLayout
            anchors.fill: parent; anchors.margins: Maui.Style.contentMargins; spacing: Maui.Style.space.small
            Maui.SectionHeader { Layout.fillWidth: true; text1: i18n("Touchpad Gestures"); text2: i18n("Use practical touchpad gestures for workspaces, zooming, and window movement."); label2.wrapMode: Text.Wrap }
            Maui.SectionItem
            {
                Layout.fillWidth: true; flat: true
                label1.text: i18n("Workspace navigation"); label1.elide: Text.ElideRight; label2.text: i18n("Use a multi-finger horizontal swipe to switch workspaces."); label2.wrapMode: Text.Wrap
                template.content: Switch
                {
                    property Item wideParent; property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)
                    function updateResponsiveParent() { if (wideParent && responsiveSectionItem) parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent }
                    onResponsiveNarrowChanged: updateResponsiveParent(); Component.onCompleted: root.responsive(this)
                    checked: root.info ? root.info.workspaceSwipeEnabled : false; Layout.fillWidth: responsiveNarrow; Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : implicitWidth
                    onToggled: if (root.info) root.info.workspaceSwipeEnabled = checked
                }
            }
            Maui.SectionItem
            {
                Layout.fillWidth: true; flat: true; enabled: root.info ? root.info.workspaceSwipeEnabled : false
                label1.text: i18n("Fingers"); label1.elide: Text.ElideRight; label2.text: i18n("Choose how many fingers trigger workspace navigation."); label2.wrapMode: Text.Wrap
                template.content: ComboBox
                {
                    property Item wideParent; property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)
                    function updateResponsiveParent() { if (wideParent && responsiveSectionItem) parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent }
                    onResponsiveNarrowChanged: updateResponsiveParent(); Component.onCompleted: root.responsive(this)
                    model: root.gestureFingerLabels; currentIndex: root.indexForValue(root.gestureFingerValues, root.info ? root.info.workspaceSwipeFingers : 3)
                    Layout.fillWidth: responsiveNarrow; Layout.minimumWidth: responsiveNarrow ? 0 : -1; Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : root.controlWidth; Layout.preferredWidth: root.controlWidth
                    onActivated: if (root.info) root.info.workspaceSwipeFingers = root.gestureFingerValues[currentIndex]
                }
            }
            Maui.SectionItem
            {
                Layout.fillWidth: true; flat: true; enabled: root.info ? root.info.workspaceSwipeEnabled : false
                label1.text: i18n("Reverse direction"); label1.elide: Text.ElideRight; label2.text: i18n("Reverse which workspace is selected by a left or right swipe."); label2.wrapMode: Text.Wrap
                template.content: Switch
                {
                    property Item wideParent; property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)
                    function updateResponsiveParent() { if (wideParent && responsiveSectionItem) parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent }
                    onResponsiveNarrowChanged: updateResponsiveParent(); Component.onCompleted: root.responsive(this)
                    checked: root.info ? root.info.workspaceSwipeInvert : true; Layout.fillWidth: responsiveNarrow; Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : implicitWidth
                    onToggled: if (root.info) root.info.workspaceSwipeInvert = checked
                }
            }
            Maui.SectionItem
            {
                Layout.fillWidth: true; flat: true; enabled: root.info ? root.info.workspaceSwipeEnabled : false
                label1.text: i18n("Swipe distance"); label1.elide: Text.ElideRight; label2.text: i18n("Set the distance used by the workspace transition."); label2.wrapMode: Text.Wrap
                template.content: SpinBox
                {
                    property Item wideParent; property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)
                    function updateResponsiveParent() { if (wideParent && responsiveSectionItem) parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent }
                    onResponsiveNarrowChanged: updateResponsiveParent(); Component.onCompleted: root.responsive(this)
                    from: 0; to: 2000; stepSize: 10; value: root.info ? root.info.workspaceSwipeDistance : 300
                    Layout.fillWidth: responsiveNarrow; Layout.minimumWidth: responsiveNarrow ? 0 : -1; Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : root.spinBoxWidth; Layout.preferredWidth: root.spinBoxWidth
                    onValueModified: if (root.info) root.info.workspaceSwipeDistance = value
                }
            }
            Maui.SectionItem
            {
                Layout.fillWidth: true; flat: true
                label1.text: i18n("Pinch to zoom"); label1.elide: Text.ElideRight; label2.text: i18n("Zoom the desktop view with a two-finger pinch gesture."); label2.wrapMode: Text.Wrap
                template.content: Switch
                {
                    property Item wideParent; property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)
                    function updateResponsiveParent() { if (wideParent && responsiveSectionItem) parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent }
                    onResponsiveNarrowChanged: updateResponsiveParent(); Component.onCompleted: root.responsive(this)
                    checked: root.info ? root.info.pinchZoomGestureEnabled : false; Layout.fillWidth: responsiveNarrow; Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : implicitWidth
                    onToggled: if (root.info) root.info.pinchZoomGestureEnabled = checked
                }
            }
            Maui.SectionItem
            {
                Layout.fillWidth: true; flat: true
                label1.text: i18n("Move active window"); label1.elide: Text.ElideRight; label2.text: i18n("Move the focused window with a multi-finger swipe."); label2.wrapMode: Text.Wrap
                template.content: Switch
                {
                    property Item wideParent; property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)
                    function updateResponsiveParent() { if (wideParent && responsiveSectionItem) parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent }
                    onResponsiveNarrowChanged: updateResponsiveParent(); Component.onCompleted: root.responsive(this)
                    checked: root.info ? root.info.moveWindowGestureEnabled : false; Layout.fillWidth: responsiveNarrow; Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : implicitWidth
                    onToggled: if (root.info) root.info.moveWindowGestureEnabled = checked
                }
            }
            Maui.SectionItem
            {
                Layout.fillWidth: true; flat: true; enabled: root.info ? root.info.moveWindowGestureEnabled : false
                label1.text: i18n("Move gesture fingers"); label1.elide: Text.ElideRight; label2.text: i18n("Choose how many fingers trigger window movement."); label2.wrapMode: Text.Wrap
                template.content: ComboBox
                {
                    property Item wideParent; property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)
                    function updateResponsiveParent() { if (wideParent && responsiveSectionItem) parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent }
                    onResponsiveNarrowChanged: updateResponsiveParent(); Component.onCompleted: root.responsive(this)
                    model: root.moveGestureFingerLabels; currentIndex: root.indexForValue(root.moveGestureFingerValues, root.info ? root.info.moveWindowGestureFingers : 4)
                    Layout.fillWidth: responsiveNarrow; Layout.minimumWidth: responsiveNarrow ? 0 : -1; Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : root.controlWidth; Layout.preferredWidth: root.controlWidth
                    onActivated: if (root.info) root.info.moveWindowGestureFingers = root.moveGestureFingerValues[currentIndex]
                }
            }
        }
    }

    Rectangle
    {
        Layout.fillWidth: true
        enabled: root.info ? root.info.available : false
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.backgroundColor
        border.width: 1
        implicitHeight: _devicesLayout.implicitHeight + Maui.Style.contentMargins * 2
        ColumnLayout
        {
            id: _devicesLayout
            anchors.fill: parent; anchors.margins: Maui.Style.contentMargins; spacing: Maui.Style.space.small
            Maui.SectionHeader { Layout.fillWidth: true; text1: i18n("Devices"); text2: i18n("Configure sensitivity for specific input devices."); label2.wrapMode: Text.Wrap }
            Repeater
            {
                model: root.info ? root.info.devices : []
                delegate: Maui.SectionItem
                {
                    required property var modelData; required property int index
                    Layout.fillWidth: true; flat: true
                    label1.text: modelData.name || i18n("Unnamed device"); label1.elide: Text.ElideRight
                    label2.text: i18n("Sensitivity: %1", Number(modelData.sensitivity).toFixed(2)); label2.elide: Text.ElideRight
                    template.content: Row
                    {
                        spacing: Maui.Style.space.tiny
                        ToolButton { icon.name: "document-edit"; display: ToolButton.IconOnly; ToolTip.visible: hovered; ToolTip.text: i18n("Edit device"); onClicked: root.editDevice(index, modelData) }
                        ToolButton { icon.name: "edit-delete"; display: ToolButton.IconOnly; ToolTip.visible: hovered; ToolTip.text: i18n("Remove device"); onClicked: root.removeInputItem(1, index) }
                    }
                }
            }
            Maui.SectionItem { Layout.fillWidth: true; flat: true; visible: !root.info || root.info.devices.length === 0; label1.text: i18n("No device overrides"); label2.text: i18n("Add a device using the + button in the Keybinds card."); label2.wrapMode: Text.Wrap }
        }
    }

    Rectangle
    {
        Layout.fillWidth: true
        enabled: root.info ? root.info.available : false
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.backgroundColor
        border.width: 1
        implicitHeight: _keybindLayout.implicitHeight + Maui.Style.contentMargins * 2
        ColumnLayout
        {
            id: _keybindLayout
            anchors.fill: parent; anchors.margins: Maui.Style.contentMargins; spacing: Maui.Style.space.small
            Maui.SectionHeader { Layout.fillWidth: true; text1: i18n("Keybinds"); text2: i18n("Manage the keyboard shortcuts used by the Hyprland Lua configuration."); label2.wrapMode: Text.Wrap }
            Maui.FlexSectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Add Keybind")
                label2.text: i18n("Create a keyboard shortcut.")
                label2.wrapMode: Text.Wrap
                Button
                {
                    text: i18n("Add Keybind")
                    Accessible.name: i18n("Add Keybind")
                    ToolTip.visible: hovered
                    ToolTip.text: i18n("Add Keybind")
                    onClicked: root.addKeybind()
                }
            }
            Repeater
            {
                model: root.info ? root.info.keybinds : []
                delegate: Maui.SectionItem
                {
                    required property var modelData; required property int index
                    Layout.fillWidth: true; flat: true
                    label1.text: modelData.key || i18n("Unnamed keybind"); label1.elide: Text.ElideRight
                    label2.text: modelData.command || modelData.action || i18n("No action"); label2.elide: Text.ElideRight; label2.wrapMode: Text.NoWrap
                    template.content: Row
                    {
                        spacing: Maui.Style.space.tiny
                        ToolButton { icon.name: "document-edit"; display: ToolButton.IconOnly; ToolTip.visible: hovered; ToolTip.text: i18n("Edit keybind"); onClicked: root.editKeybind(index, modelData) }
                        ToolButton { icon.name: "edit-delete"; display: ToolButton.IconOnly; ToolTip.visible: hovered; ToolTip.text: i18n("Remove keybind"); onClicked: root.removeKeybind(index) }
                    }
                }
            }
            Maui.SectionItem
            {
                Layout.fillWidth: true; flat: true; visible: !root.info || root.info.keybinds.length === 0
                label1.text: i18n("No keybinds"); label2.text: i18n("Add a shortcut using the button above."); label2.wrapMode: Text.Wrap
            }
        }
    }

    Maui.InfoDialog
    {
        id: _removeInputDialog
        padding: 0
        spacing: Maui.Style.space.small
        Binding {
            target: _removeInputDialog.contentItem
            property: "rightPadding"
            value: Maui.Style.contentMargins + _removeInputDialog.contentItem.effectiveScrollBarWidth
        }
        Binding {
            target: _removeInputDialog.footer
            property: "padding"
            value: Maui.Style.contentMargins
        }
        width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
        height: parent ? Math.min(implicitHeight, parent.height - topMargin - bottomMargin) : implicitHeight
        title: root.inputItemType === 1 ? i18n("Remove Device") : i18n("Remove Keybind")
        Label { Layout.fillWidth: true; text: root.inputItemType === 1 ? i18n("Remove this device override?") : i18n("Remove this keybind?"); wrapMode: Text.WordWrap }
        standardButtons: Dialog.Cancel | Dialog.Apply
        property Action dialogCancelAction: Action { text: i18n("Cancel"); onTriggered: _removeInputDialog.close() }
        property Action dialogApplyAction: Action
        {
            text: i18n("Remove")
            Maui.Controls.status: Maui.Controls.Negative
            onTriggered:
            {
                if (root.info)
                {
                    if (root.inputItemType === 1) root.info.removeDevice(root.pendingDeviceIndex)
                    else root.info.removeKeybind(root.pendingKeybindIndex)
                }
                _removeInputDialog.close()
            }
        }
        onClosed: { root.pendingKeybindIndex = -1; root.pendingDeviceIndex = -1 }
        Component.onCompleted: {
            standardButton(Dialog.Cancel).action = _removeInputDialog.dialogCancelAction
            standardButton(Dialog.Cancel).text = Qt.binding(() => _removeInputDialog.dialogCancelAction.text)
            standardButton(Dialog.Cancel).enabled = Qt.binding(() => _removeInputDialog.dialogCancelAction.enabled)
            standardButton(Dialog.Apply).action = _removeInputDialog.dialogApplyAction
            standardButton(Dialog.Apply).text = Qt.binding(() => _removeInputDialog.dialogApplyAction.text)
            standardButton(Dialog.Apply).enabled = Qt.binding(() => _removeInputDialog.dialogApplyAction.enabled)
            standardButton(Dialog.Apply).Maui.Controls.status = Qt.binding(() => _removeInputDialog.dialogApplyAction.Maui.Controls.status)
        }
    }

    Maui.InfoDialog
    {
        id: _inputDialog
        padding: 0
        spacing: Maui.Style.space.small
        Binding {
            target: _inputDialog.contentItem
            property: "rightPadding"
            value: Maui.Style.contentMargins + _inputDialog.contentItem.effectiveScrollBarWidth
        }
        Binding {
            target: _inputDialog.footer
            property: "padding"
            value: Maui.Style.contentMargins
        }
        width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
        height: parent ? Math.min(implicitHeight, parent.height - topMargin - bottomMargin) : implicitHeight
        title: root.inputItemType === 1
            ? (root.editingDeviceIndex >= 0 ? i18n("Modify Device") : i18n("Add Device"))
            : (root.editingKeybindIndex >= 0 ? i18n("Modify Keybind") : i18n("Add Keybind"))
        Maui.FlexSectionItem
        {
            leftPadding: 0
            rightPadding: 0
            Layout.fillWidth: true
            label1.text: i18n("Input type")
            enabled: root.editingKeybindIndex < 0 && root.editingDeviceIndex < 0
            label2.text: i18n("Choose whether to add a keybind or a device override.")
            ComboBox
            {
                id: _inputTypeCombo
                Layout.fillWidth: true
                model: root.inputItemTypeLabels
                currentIndex: root.inputItemType
                enabled: root.editingKeybindIndex < 0 && root.editingDeviceIndex < 0
                onActivated: root.inputItemType = currentIndex
            }
        }

        Maui.FlexSectionItem
        {
            leftPadding: 0
            rightPadding: 0
            Layout.fillWidth: true
            visible: root.inputItemType === 0
            label1.text: i18n("Key combination")
            label2.text: i18n("Click the recorder, press the combination, and release the keys.")
            Button
            {
                id: _recordKeyButton
                Layout.fillWidth: true
                text: root.recordedKey.length ? root.recordedKey : i18n("Click to record")
                focusPolicy: Qt.StrongFocus
                onClicked: { forceActiveFocus(); root.recordedKey = _keyField.text }
                Keys.onPressed: function(event) { root.captureKey(event) }
            }
        }

        Maui.FlexSectionItem
        {
            leftPadding: 0
            rightPadding: 0
            Layout.fillWidth: true
            visible: root.inputItemType === 0
            label1.text: i18n("Command")
            label2.text: i18n("Enter the command or dispatcher run by this shortcut.")
            Maui.TextField { id: _commandField; Layout.fillWidth: true; Layout.maximumWidth: root.textFieldWidth; Layout.preferredWidth: root.textFieldWidth; placeholderText: i18n("nudge-osd --volume-up"); onAccepted: root.applyInputItem() }
        }

        Maui.FlexSectionItem
        {
            leftPadding: 0
            rightPadding: 0
            Layout.fillWidth: true
            visible: root.inputItemType === 1
            label1.text: i18n("Device name")
            label2.text: i18n("Use the exact name reported by Hyprland for this device.")
            Maui.TextField { id: _deviceNameField; Layout.fillWidth: true; Layout.maximumWidth: root.textFieldWidth; Layout.preferredWidth: root.textFieldWidth; placeholderText: i18n("epic-mouse-v1") }
        }

        Maui.FlexSectionItem
        {
            leftPadding: 0
            rightPadding: 0
            Layout.fillWidth: true
            visible: root.inputItemType === 1
            label1.text: i18n("Sensitivity")
            label2.text: i18n("Set device sensitivity from -1.0 to 1.0.")
            SpinBox
            {
                id: _deviceSensitivitySpinBox
                from: -10; to: 10; stepSize: 1
                textFromValue: function(value) { return (value / 10).toFixed(1) }
                valueFromText: function(text) { return Math.round(Number(text) * 10) }
                value: Math.round(root.editingDeviceSensitivity * 10)
                Layout.maximumWidth: root.spinBoxWidth
                Layout.preferredWidth: root.spinBoxWidth
            }
        }

        TextField { id: _keyField; visible: false; text: root.recordedKey }
        standardButtons: Dialog.Cancel | Dialog.Apply
        property Action dialogCancelAction: Action { text: i18n("Cancel"); onTriggered: _inputDialog.close() }
        property Action dialogApplyAction: Action
        {
            text: root.inputItemType === 1 ? (root.editingDeviceIndex >= 0 ? i18n("Apply") : i18n("Save")) : (root.editingKeybindIndex >= 0 ? i18n("Apply") : i18n("Save"))
            enabled: root.info && (root.inputItemType === 1 ? _deviceNameField.text.trim().length > 0 : _keyField.text.trim().length > 0 && _commandField.text.trim().length > 0)
            onTriggered: root.applyInputItem()
        }
        onOpened:
        {
            _inputTypeCombo.currentIndex = root.inputItemType
            if (root.inputItemType === 1) _deviceNameField.forceActiveFocus()
            else _recordKeyButton.forceActiveFocus()
        }
        onClosed: root.clearInputEditor()
        Component.onCompleted: {
            standardButton(Dialog.Cancel).action = _inputDialog.dialogCancelAction
            standardButton(Dialog.Cancel).text = Qt.binding(() => _inputDialog.dialogCancelAction.text)
            standardButton(Dialog.Cancel).enabled = Qt.binding(() => _inputDialog.dialogCancelAction.enabled)
            standardButton(Dialog.Apply).action = _inputDialog.dialogApplyAction
            standardButton(Dialog.Apply).text = Qt.binding(() => _inputDialog.dialogApplyAction.text)
            standardButton(Dialog.Apply).enabled = Qt.binding(() => _inputDialog.dialogApplyAction.enabled)
        }
    }

    Maui.InfoDialog
    {
        id: _inputMethodsDialog
        padding: 0
        spacing: Maui.Style.space.small
        Binding {
            target: _inputMethodsDialog.contentItem
            property: "rightPadding"
            value: Maui.Style.contentMargins + _inputMethodsDialog.contentItem.effectiveScrollBarWidth
        }
        Binding {
            target: _inputMethodsDialog.contentItem
            property: "topPadding"
            value: 0
        }
        Binding {
            target: _inputMethodsDialog.footer
            property: "padding"
            value: Maui.Style.contentMargins
        }
        width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
        height: Math.min(implicitHeight, keyboardLayoutsOnly ? Maui.Style.units.gridUnit * 24 : implicitHeight,
                         parent ? parent.height - topMargin - bottomMargin : implicitHeight)
        implicitWidth: Maui.Style.units.gridUnit * 22
        modal: true
        property bool keyboardLayoutsOnly: false
        title: keyboardLayoutsOnly ? i18n("Keyboard layouts") : i18n("Input Methods")
        standardButtons: Dialog.Close
        property Action dialogCloseAction: Action { text: i18n("Close"); onTriggered: _inputMethodsDialog.close() }
        header: ColumnLayout
        {
            spacing: _inputMethodsDialog.spacing

            Maui.DialogHeader
            {
                Layout.fillWidth: true
                title: _inputMethodsDialog.title
                onCloseRequested: _inputMethodsDialog.reject()
            }

            Maui.FlexSectionItem
            {
                leftPadding: 0
                rightPadding: 0
                Layout.fillWidth: true
                Layout.leftMargin: _inputMethodsDialog.contentItem.leftPadding
                Layout.rightMargin: _inputMethodsDialog.contentItem.rightPadding
                Layout.topMargin: Maui.Style.contentMargins
                flat: true
                wide: false
                label1.text: _inputMethodsDialog.keyboardLayoutsOnly ? i18n("Keyboard layouts") : i18n("Input Methods")
                label2.text: _inputMethodsDialog.keyboardLayoutsOnly ? i18n("Choose keyboard layouts for this group.")
                    : i18n("Choose installed input methods for this group.")
                label2.wrapMode: Text.Wrap
                Maui.TextField
                {
                    id: _inputMethodSearch
                    Layout.fillWidth: true
                    placeholderText: _inputMethodsDialog.keyboardLayoutsOnly ? i18n("Search keyboard layouts") : i18n("Search input methods")
                }
            }
        }
        Maui.FlexSectionItem
        {
            leftPadding: 0
            rightPadding: 0
            Layout.fillWidth: true
            visible: root.inputMethods && root.inputMethods.error.length > 0
            flat: false
            iconSource: "emblem-error"
            label1.text: i18n("Input Methods")
            label2.text: root.inputMethods ? root.inputMethods.error : ""
            label2.wrapMode: Text.Wrap
        }
        Maui.FlexSectionItem
        {
            leftPadding: 0
            rightPadding: 0
            Layout.fillWidth: true
            visible: root.filteredInputMethods.length === 0
            flat: true
            label1.text: _inputMethodsDialog.keyboardLayoutsOnly ? i18n("No keyboard layouts found") : i18n("No input methods found")
            label2.text: _inputMethodSearch.text.trim().length || _inputMethodsDialog.keyboardLayoutsOnly
                ? "" : i18n("Install an Fcitx engine to add a language.")
            label2.wrapMode: Text.Wrap
        }
        Repeater
        {
            model: root.filteredInputMethods
            delegate: Maui.FlexSectionItem
            {
                id: inputMethodRow
                readonly property bool requiredLayout: _inputMethodsDialog.keyboardLayoutsOnly
                    && root.inputMethods.methods.length > 0 && root.inputMethods.methods[0].id === modelData.id
                leftPadding: 0
                rightPadding: 0
                required property var modelData
                Layout.fillWidth: true
                flat: true
                label1.text: modelData.name
                label2.text: requiredLayout ? i18n("Required for direct keyboard input.") : modelData.shortLabel
                label2.wrapMode: Text.Wrap
                enabled: root.inputMethods.available && !root.inputMethods.busy
                Switch
                {
                    enabled: !inputMethodRow.requiredLayout
                    checked: root.inputMethods.methods.some(method => method.id === modelData.id)
                    Accessible.name: modelData.name
                    onClicked: root.inputMethods.setEnabled(modelData.id, checked)
                }
                ToolButton
                {
                    visible: modelData.configurable
                    icon.name: "configure"
                    display: ToolButton.IconOnly
                    Accessible.name: i18n("Configure %1", modelData.name)
                    onClicked: {
                        _inputMethodsDialog.close()
                        root.openInputMethodConfiguration(modelData.id, modelData.name)
                    }
                }
            }
        }
        Component.onCompleted: {
            standardButton(Dialog.Close).action = _inputMethodsDialog.dialogCloseAction
            standardButton(Dialog.Close).text = Qt.binding(() => _inputMethodsDialog.dialogCloseAction.text)
            standardButton(Dialog.Close).enabled = Qt.binding(() => _inputMethodsDialog.dialogCloseAction.enabled)
        }
    }

    Maui.InfoDialog
    {
        id: _inputGroupDialog
        padding: 0
        spacing: Maui.Style.space.small
        Binding {
            target: _inputGroupDialog.contentItem
            property: "rightPadding"
            value: Maui.Style.contentMargins + _inputGroupDialog.contentItem.effectiveScrollBarWidth
        }
        Binding {
            target: _inputGroupDialog.footer
            property: "padding"
            value: Maui.Style.contentMargins
        }
        width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
        height: parent ? Math.min(implicitHeight, parent.height - topMargin - bottomMargin) : implicitHeight
        modal: true
        property string originalGroup: ""
        readonly property bool editing: originalGroup.length > 0
        readonly property bool duplicateName: editing && root.inputMethods
            && _inputGroupName.text.trim() !== originalGroup
            && root.inputMethods.groups.indexOf(_inputGroupName.text.trim()) >= 0
        title: editing ? i18n("Edit group") : i18n("Add group")
        standardButtons: Dialog.Cancel | Dialog.Apply
        property Action dialogCancelAction: Action { text: i18n("Cancel"); onTriggered: _inputGroupDialog.close() }
        Maui.FlexSectionItem
        {
            leftPadding: 0
            rightPadding: 0
            Layout.fillWidth: true
            flat: true
            wide: false
            label1.text: i18n("Name")
            label2.text: _inputGroupDialog.duplicateName ? i18n("An input method group with this name already exists")
                : _inputGroupDialog.editing ? i18n("Keyboard layout and input methods are preserved.")
                : i18n("New groups keep your keyboard layout.")
            label2.wrapMode: Text.Wrap
            Maui.TextField
            {
                id: _inputGroupName
                Layout.fillWidth: true
                Maui.Controls.status: _inputGroupDialog.duplicateName ? Maui.Controls.Negative : Maui.Controls.Normal
                onAccepted: _inputGroupDialog.dialogApplyAction.trigger()
            }

        }
        Maui.FlexSectionItem
        {
            leftPadding: 0
            rightPadding: 0
            Layout.fillWidth: true
            visible: root.inputMethods && root.inputMethods.error.length > 0
            flat: false
            iconSource: "emblem-error"
            label1.text: i18n("Input Methods")
            label2.text: root.inputMethods ? root.inputMethods.error : ""
            label2.wrapMode: Text.Wrap
        }
        Maui.FlexSectionItem
        {
            leftPadding: 0
            rightPadding: 0
            Layout.fillWidth: true
            visible: _inputGroupDialog.editing
            enabled: root.inputMethods && root.inputMethods.available && !root.inputMethods.busy
                && root.inputMethods.group === _inputGroupDialog.originalGroup
            flat: true
            wide: false
            label1.text: i18n("Keyboard layouts")
            label2.text: i18n("Choose keyboard layouts for this group.")
            label2.wrapMode: Text.Wrap
            Button
            {
                text: i18n("Manage")
                onClicked: {
                    _inputMethodsDialog.keyboardLayoutsOnly = true
                    _inputMethodSearch.clear()
                    root.inputMethods.refresh()
                    _inputMethodsDialog.open()
                }
            }
        }
        property Action dialogApplyAction: Action {
            text: _inputGroupDialog.editing ? i18n("Save") : i18n("Add")
            enabled: root.inputMethods && root.inputMethods.available && !root.inputMethods.busy
                && _inputGroupName.text.trim().length > 0 && !_inputGroupDialog.duplicateName
                && (!_inputGroupDialog.editing || _inputGroupName.text.trim() !== _inputGroupDialog.originalGroup)
            onTriggered: {
                if (_inputGroupDialog.editing)
                    root.inputMethods.renameGroup(_inputGroupDialog.originalGroup, _inputGroupName.text)
                else
                    root.inputMethods.addGroup(_inputGroupName.text)
            }
        }
        Component.onCompleted: {
            standardButton(Dialog.Apply).action = _inputGroupDialog.dialogApplyAction
            standardButton(Dialog.Apply).text = Qt.binding(() => _inputGroupDialog.dialogApplyAction.text)
            standardButton(Dialog.Apply).enabled = Qt.binding(() => _inputGroupDialog.dialogApplyAction.enabled)
            standardButton(Dialog.Cancel).action = _inputGroupDialog.dialogCancelAction
            standardButton(Dialog.Cancel).text = Qt.binding(() => _inputGroupDialog.dialogCancelAction.text)
            standardButton(Dialog.Cancel).enabled = Qt.binding(() => _inputGroupDialog.dialogCancelAction.enabled)
        }
    }

    Connections
    {
        target: root.inputMethods
        function onGroupAdded() { _inputGroupDialog.close() }
        function onGroupRenamed() { _inputGroupDialog.close() }
        function onOptionsSaved() { _inputOptionsDialog.pendingOptions = ({}) }
    }

    Maui.InfoDialog
    {
        id: _inputOptionsDialog
        padding: 0
        spacing: Maui.Style.space.small
        Binding {
            target: _inputOptionsDialog.contentItem
            property: "rightPadding"
            value: Maui.Style.contentMargins + _inputOptionsDialog.contentItem.effectiveScrollBarWidth
        }
        Binding {
            target: _inputOptionsDialog.footer
            property: "padding"
            value: Maui.Style.contentMargins
        }
        width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
        height: parent ? Math.min(implicitHeight, parent.height - topMargin - bottomMargin) : implicitHeight
        implicitWidth: Maui.Style.units.gridUnit * 22
        modal: true
        property string targetId: ""
        standardButtons: Dialog.Cancel | Dialog.Apply
        property Action dialogCancelAction: Action {
            text: i18n("Cancel")
            onTriggered: _inputOptionsDialog.close()
        }
        property Action dialogApplyAction: Action {
            text: i18n("Apply")
            enabled: root.inputMethods && root.inputMethods.available && !root.inputMethods.busy
                && Object.keys(_inputOptionsDialog.pendingOptions).length > 0
            onTriggered: root.inputMethods.applyOptions(_inputOptionsDialog.pendingOptions)
        }
        property var pendingOptions: ({})

        function stage(path, value, original)
        {
            let changes = Object.assign({}, pendingOptions)
            if (value === original) delete changes[path]
            else changes[path] = value
            pendingOptions = changes
        }
        onOpened: pendingOptions = ({})
        onClosed: pendingOptions = ({})
        Maui.FlexSectionItem
        {
            leftPadding: 0
            rightPadding: 0
            Layout.fillWidth: true
            visible: root.inputMethods && root.inputMethods.error.length > 0
            flat: false
            iconSource: "emblem-error"
            label1.text: i18n("Input Methods")
            label2.text: root.inputMethods ? root.inputMethods.error : ""
            label2.wrapMode: Text.Wrap
        }
        Repeater
        {
            model: root.inputMethodOptions
            delegate: Maui.FlexSectionItem
            {
                leftPadding: 0
                rightPadding: 0
                id: optionRow
                required property var modelData
                property string editedValue: modelData.value
                onEditedValueChanged: _inputOptionsDialog.stage(modelData.path, editedValue, modelData.value)
                readonly property bool listOption: modelData.kind === "List|String"
                readonly property bool textOption: modelData.kind !== "Boolean" && modelData.kind !== "Enum" && modelData.kind !== "Unsupported" && modelData.kind !== "Integer"
                Layout.fillWidth: true
                flat: true
                wide: modelData.kind === "Boolean"
                enabled: root.inputMethods.available && !root.inputMethods.busy
                label1.text: modelData.name
                label1.wrapMode: Text.Wrap
                label2.text: modelData.kind === "Unsupported" ? i18n("This option requires a dedicated editor.")
                    : listOption ? i18n("Enter one value per line.") : modelData.help
                label2.wrapMode: Text.Wrap

                Switch
                {
                    visible: optionRow.modelData.kind === "Boolean"
                    checked: optionRow.editedValue === "True"
                    Accessible.name: optionRow.modelData.name
                    onClicked: optionRow.editedValue = checked ? "True" : "False"
                }
                ComboBox
                {
                    popupScrollBar: true
                    visible: optionRow.modelData.kind === "Enum"
                    model: {
                        let labels = []
                        for (const choice of optionRow.modelData.choices) labels.push(choice.label)
                        return labels
                    }
                    Layout.fillWidth: true
                    currentIndex: {
                        for (let i = 0; i < optionRow.modelData.choices.length; ++i)
                            if (optionRow.modelData.choices[i].value === optionRow.editedValue) return i
                        return -1
                    }
                    onActivated: optionRow.editedValue = optionRow.modelData.choices[currentIndex].value
                }
                SpinBox
                {
                    visible: optionRow.modelData.kind === "Integer"
                    from: String(optionRow.modelData.minimum).length ? Number(optionRow.modelData.minimum) : -2147483648
                    to: String(optionRow.modelData.maximum).length ? Number(optionRow.modelData.maximum) : 2147483647
                    value: optionRow.modelData.kind === "Integer" ? Number(optionRow.editedValue) : 0
                    editable: true
                    Accessible.name: optionRow.modelData.name
                    Layout.fillWidth: true
                    onValueModified: optionRow.editedValue = String(value)
                }
                Maui.TextField
                {
                    id: optionText
                    visible: optionRow.textOption && !optionRow.listOption
                    text: optionRow.editedValue
                    Accessible.name: optionRow.modelData.name
                    Layout.fillWidth: true
                    onTextEdited: optionRow.editedValue = text
                }
                TextArea
                {
                    id: optionLines
                    visible: optionRow.listOption
                    text: optionRow.editedValue
                    Accessible.name: optionRow.modelData.name
                    onTextChanged: if (activeFocus) optionRow.editedValue = text
                    wrapMode: TextEdit.Wrap
                    Layout.fillWidth: true
                }

            }
        }
        Component.onCompleted: {
            standardButton(Dialog.Cancel).action = _inputOptionsDialog.dialogCancelAction
            standardButton(Dialog.Cancel).text = Qt.binding(() => _inputOptionsDialog.dialogCancelAction.text)
            standardButton(Dialog.Cancel).enabled = Qt.binding(() => _inputOptionsDialog.dialogCancelAction.enabled)
            standardButton(Dialog.Apply).action = _inputOptionsDialog.dialogApplyAction
            standardButton(Dialog.Apply).text = Qt.binding(() => _inputOptionsDialog.dialogApplyAction.text)
            standardButton(Dialog.Apply).enabled = Qt.binding(() => _inputOptionsDialog.dialogApplyAction.enabled)
        }
    }
}
