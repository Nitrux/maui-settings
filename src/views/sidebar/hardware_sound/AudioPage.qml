import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import org.mauikit.controls as Maui

Maui.ScrollColumn
{
    id: root
    anchors.fill: parent
    spacing: Maui.Style.space.big

    readonly property var controller: audioController
    readonly property color volumeBarColor: Maui.Theme.highlightColor
    readonly property color mutedVolumeBarColor: Maui.Theme.disabledTextColor
    property bool showHiddenOutputs: false
    property bool showHiddenInputs: false

    function reloadSettings()
    {
        if (controller)
            controller.refresh()
    }

    function saveSettings()
    {
        return true
    }

    function updateMonitoring()
    {
        if (!controller)
            return
        if (visible)
            controller.start()
        else
            controller.stop()
    }

    onVisibleChanged: updateMonitoring()
    Component.onCompleted: updateMonitoring()
    Component.onDestruction: if (controller) controller.stop()

    Maui.SectionHeader
    {
        Layout.fillWidth: true
        text1: i18n("Audio")
        text2: i18n("Manage PipeWire playback, recording, and application audio.")
    }

    Rectangle
    {
        Layout.fillWidth: true
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.backgroundColor
        border.width: 1
        implicitHeight: outputLayout.implicitHeight + Maui.Style.contentMargins * 2

        ColumnLayout
        {
            id: outputLayout
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            spacing: Maui.Style.space.small
            Maui.SectionHeader
            {
                Layout.fillWidth: true
                text1: i18n("Output Devices")
                text2: i18n("Select the default playback device and adjust its volume.")
                label2.wrapMode: Text.Wrap
            }
            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Show hidden devices")
                label1.elide: Text.ElideRight
                label2.text: i18n("Display devices hidden with the Hide action.")
                label2.wrapMode: Text.Wrap
                template.content: Switch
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
                    Layout.alignment: Qt.AlignRight
                    Layout.minimumWidth: responsiveNarrow ? 0 : -1
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : implicitWidth
                    Layout.preferredWidth: implicitWidth
                    checked: root.showHiddenOutputs
                    onToggled: root.showHiddenOutputs = checked
                }
            }
            Repeater
            {
                model: controller ? controller.sinks.filter(function(device) { return root.showHiddenOutputs || !device.hidden }) : []
                delegate: Maui.SectionItem
                {
                    property var audioObject: modelData
                    Layout.fillWidth: true
                    flat: true
                    label1.text: audioObject.description || audioObject.name
                    label1.elide: Text.ElideRight
                    label2.text: (audioObject.default ? i18n("Default output • %1", audioObject.volume) + "%" : i18n("Available output • %1", audioObject.volume) + "%")
                    label2.wrapMode: Text.Wrap
                    template.content: RowLayout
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
                        Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 30
                        Layout.preferredWidth: Maui.Style.units.gridUnit * 30

                        spacing: Maui.Style.space.small
                        Slider
                        {
                            Layout.fillWidth: true
                            Layout.preferredWidth: Maui.Style.units.gridUnit * 18
                            Maui.Theme.highlightColor: audioObject.muted ? root.mutedVolumeBarColor : root.volumeBarColor
                            from: 0
                            to: 150
                            stepSize: 1
                            value: audioObject.volume
                            enabled: audioObject.hasVolume && audioObject.volumeWritable
                            onMoved: if (controller) controller.setVolume(audioObject.index, value)
                            onPressedChanged: if (!pressed && controller) controller.refresh()
                        }
                        ToolButton
                        {
                            icon.name: audioObject.muted ? "audio-volume-muted" : "audio-volume-high"
                            display: ToolButton.IconOnly
                            checkable: false
                            onClicked: if (controller) controller.setMuted(audioObject.index, !audioObject.muted)
                        }
                        ToolButton
                        {
                            icon.name: "edit-pin"
                            display: ToolButton.IconOnly
                            enabled: !audioObject.default
                            ToolTip.text: i18n("Set as default device")
                            ToolTip.visible: hovered
                            onClicked: if (controller) controller.setDefault(audioObject.index)
                        }
                        ToolButton
                        {
                            icon.name: audioObject.hidden ? "view-visible" : "view-hidden"
                            display: ToolButton.IconOnly
                            ToolTip.text: audioObject.hidden ? i18n("Show device") : i18n("Hide device")
                            ToolTip.visible: hovered
                            onClicked: if (controller) controller.setDeviceHidden(audioObject.name, !audioObject.hidden)
                        }
                    }
                }
            }
            Maui.SectionItem
            {
                Layout.fillWidth: true
                visible: !controller || controller.sinks.filter(function(device) { return root.showHiddenOutputs || !device.hidden }).length === 0
                flat: true
                label1.text: controller && controller.sinks.length > 0 ? i18n("All output devices are hidden") : i18n("No output devices found")
                label2.text: controller && controller.sinks.length > 0 ? i18n("Enable Show hidden devices to display them.") : i18n("PipeWire has not exposed a playback device.")
                label2.wrapMode: Text.Wrap
            }
        }
    }

Rectangle
    {
        Layout.fillWidth: true
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.backgroundColor
        border.width: 1
        implicitHeight: inputLayout.implicitHeight + Maui.Style.contentMargins * 2

        ColumnLayout
        {
            id: inputLayout
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            spacing: Maui.Style.space.small

            Maui.SectionHeader
            {
                Layout.fillWidth: true
                text1: i18n("Input Devices")
                text2: i18n("Select the default recording device and adjust its volume.")
                label2.wrapMode: Text.Wrap
            }
            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Show hidden devices")
                label1.elide: Text.ElideRight
                label2.text: i18n("Display devices hidden with the Hide action.")
                label2.wrapMode: Text.Wrap
                template.content: Switch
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
                    Layout.alignment: Qt.AlignRight
                    Layout.minimumWidth: responsiveNarrow ? 0 : -1
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : implicitWidth
                    Layout.preferredWidth: implicitWidth
                    checked: root.showHiddenInputs
                    onToggled: root.showHiddenInputs = checked
                }
            }

            Repeater
            {
                model: controller ? controller.sources.filter(function(device) { return root.showHiddenInputs || !device.hidden }) : []
                delegate: Maui.SectionItem
                {
                    property var audioObject: modelData
                    Layout.fillWidth: true
                    flat: true
                    label1.text: audioObject.description || audioObject.name
                    label1.elide: Text.ElideRight
                    label2.text: (audioObject.default ? i18n("Default input • %1", audioObject.volume) + "%" : i18n("Available input • %1", audioObject.volume) + "%")
                    label2.wrapMode: Text.Wrap

                    template.content: RowLayout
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
                        Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 30
                        Layout.preferredWidth: Maui.Style.units.gridUnit * 30

                        spacing: Maui.Style.space.small

                        Slider
                        {
                            Layout.fillWidth: true
                            Layout.preferredWidth: Maui.Style.units.gridUnit * 18
                            Maui.Theme.highlightColor: audioObject.muted ? root.mutedVolumeBarColor : root.volumeBarColor
                            from: 0
                            to: 150
                            stepSize: 1
                            value: audioObject.volume
                            enabled: audioObject.hasVolume && audioObject.volumeWritable
                            onMoved: if (controller) controller.setVolume(audioObject.index, value)
                            onPressedChanged: if (!pressed && controller) controller.refresh()
                        }

                        ToolButton
                        {
                            icon.name: audioObject.muted ? "microphone-sensitivity-muted" : "audio-input-microphone"
                            display: ToolButton.IconOnly
                            checkable: false
                            onClicked: {
                                if (controller) controller.setSourceMuted(audioObject.index, !audioObject.muted)
                            }
                        }

                        ToolButton
                        {
                            icon.name: "edit-pin"
                            display: ToolButton.IconOnly
                            enabled: !audioObject.default
                            ToolTip.text: i18n("Set as default device")
                            ToolTip.visible: hovered
                            onClicked: if (controller) controller.setDefault(audioObject.index)
                        }
                        ToolButton
                        {
                            icon.name: audioObject.hidden ? "view-visible" : "view-hidden"
                            display: ToolButton.IconOnly
                            ToolTip.text: audioObject.hidden ? i18n("Show device") : i18n("Hide device")
                            ToolTip.visible: hovered
                            onClicked: if (controller) controller.setDeviceHidden(audioObject.name, !audioObject.hidden)
                        }
                    }
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                visible: !controller || controller.sources.filter(function(device) { return root.showHiddenInputs || !device.hidden }).length === 0
                flat: true
                label1.text: controller && controller.sources.length > 0 ? i18n("All input devices are hidden") : i18n("No input devices found")
                label2.text: controller && controller.sources.length > 0 ? i18n("Enable Show hidden devices to display them.") : i18n("PipeWire has not exposed a recording device.")
                label2.wrapMode: Text.Wrap
            }
        }
    }

    Connections
    {
        target: root.controller
        function onBluetoothCodecFailed(device)
        {
            Maui.App.rootComponent.notify("dialog-error", i18n("Bluetooth Audio"),
                                          i18n("Could not switch the Bluetooth codec for %1.", device))
        }
    }

    Rectangle
    {
        Layout.fillWidth: true
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.backgroundColor
        visible: bluetoothDevices.count > 0
        implicitHeight: bluetoothLayout.implicitHeight + Maui.Style.contentMargins * 2
        ColumnLayout
        {
            id: bluetoothLayout
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            spacing: Maui.Style.space.small
            Maui.SectionHeader
            {
                Layout.fillWidth: true
                text1: i18n("Bluetooth Audio")
                text2: i18n("Automatic uses the highest priority audio profile available for each device.")
                label2.wrapMode: Text.Wrap
            }
            Repeater
            {
                id: bluetoothDevices
                readonly property real volumeGroupWidth: {
                    for (let i = 0; i < count; ++i) {
                        const row = itemAt(i)
                        if (row && row.device.incoming)
                            return row.volumeGroupWidth
                    }
                    return 0
                }
                model: root.controller ? root.controller.bluetoothAudio : []

                delegate: Maui.FlexSectionItem
                {
                    id: bluetoothRow
                    readonly property real volumeGroupWidth: bluetoothVolume.parent.width
                    required property var modelData
                    readonly property var device: modelData
                    readonly property bool selectable: device.codecs.length > 0
                    label1.text: device.description || device.name
                    label1.elide: Text.ElideRight
                    label2.text: {
                        const details = [device.incoming ? i18n("Incoming audio") : i18n("Audio output")]
                        if (device.codec)
                            details.push(i18n("Codec: %1", device.codec))
                        if (device.rate)
                            details.push(i18n("%1 Hz", device.rate))
                        if (device.incoming)
                            details.push(Math.round(bluetoothVolume.value) + "%")
                        else if (!selectable)
                            details.push(i18n("Codec negotiated automatically"))
                        return details.join(" • ")
                    }
                    label2.wrapMode: Text.Wrap

                    ComboBox
                    {
                        visible: bluetoothRow.selectable
                        Layout.fillWidth: true
                        Layout.preferredWidth: bluetoothDevices.volumeGroupWidth
                                               || (bluetoothVolume.implicitWidth + parent.spacing + bluetoothMute.implicitWidth)
                        Accessible.name: i18n("Preferred codec for %1", bluetoothRow.device.description)
                        model: [i18n("Automatic"), ...bluetoothRow.device.codecs]
                        currentIndex: bluetoothRow.device.codecs.indexOf(bluetoothRow.device.preferred) + 1
                        onActivated: (index) => root.controller.setBluetoothCodec(bluetoothRow.device.address,
                                                                                 index ? bluetoothRow.device.codecs[index - 1] : "")
                    }

                    Slider
                    {
                        id: bluetoothVolume
                        visible: bluetoothRow.device.incoming
                        Layout.fillWidth: true
                        Maui.Theme.highlightColor: bluetoothRow.device.muted ? root.mutedVolumeBarColor : root.volumeBarColor
                        from: 0
                        to: 150
                        stepSize: 1
                        value: bluetoothRow.device.volume
                        Accessible.name: i18n("Volume for %1", bluetoothRow.device.description)
                        onMoved: root.controller.setVolume(bluetoothRow.device.index, value)
                        onPressedChanged: if (!pressed) root.controller.refresh()
                    }

                    ToolButton
                    {
                        id: bluetoothMute
                        visible: bluetoothRow.device.incoming
                        icon.name: bluetoothRow.device.muted ? "audio-volume-muted" : "audio-volume-high"
                        display: ToolButton.IconOnly
                        onClicked: root.controller.setMuted(bluetoothRow.device.index, !bluetoothRow.device.muted)
                    }
                }
            }
        }
    }

    Rectangle
    {
        Layout.fillWidth: true
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.backgroundColor
        border.width: 1
        implicitHeight: streamsLayout.implicitHeight + Maui.Style.contentMargins * 2
        ColumnLayout
        {
            id: streamsLayout
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            spacing: Maui.Style.space.small
            Maui.SectionHeader
            {
                Layout.fillWidth: true
                text1: i18n("Application Audio")
                text2: i18n("Audio streams currently connected to PipeWire.")
                label2.wrapMode: Text.Wrap
            }
            Repeater
            {
                model: controller ? controller.playbackStreams : []
                delegate: Maui.SectionItem
                {
                    property var audioObject: modelData
                    Layout.fillWidth: true
                    flat: true
                    label1.text: audioObject.name || audioObject.description
                    label1.elide: Text.ElideRight
                    label2.text: i18n("Playback stream • %1", audioObject.volume) + "%"
                    label2.wrapMode: Text.Wrap
                    template.content: RowLayout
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
                        Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 30
                        Layout.preferredWidth: Maui.Style.units.gridUnit * 30
                        spacing: Maui.Style.space.small
                        Slider
                        {
                            Layout.fillWidth: true
                            Layout.preferredWidth: Maui.Style.units.gridUnit * 18
                            Maui.Theme.highlightColor: audioObject.muted ? root.mutedVolumeBarColor : root.volumeBarColor
                            from: 0
                            to: 150
                            stepSize: 1
                            value: audioObject.volume
                            enabled: audioObject.hasVolume && audioObject.volumeWritable
                            onMoved: if (controller) controller.setVolume(audioObject.index, value)
                            onPressedChanged: if (!pressed && controller) controller.refresh()
                        }
                        ToolButton
                        {
                            icon.name: audioObject.muted ? "audio-volume-muted" : "audio-volume-high"
                            display: ToolButton.IconOnly
                            checkable: false
                            onClicked: if (controller) controller.setMuted(audioObject.index, !audioObject.muted)
                        }
                        ToolButton
                        {
                            icon.name: "edit-pin"
                            display: ToolButton.IconOnly
                            enabled: false
                            opacity: 0
                        }
                        ToolButton
                        {
                            icon.name: "view-hidden"
                            display: ToolButton.IconOnly
                            enabled: false
                            opacity: 0
                        }
                        }
                    }
                }
            Repeater
            {
                model: controller ? controller.captureStreams : []
                delegate: Maui.SectionItem
                {
                    property var audioObject: modelData
                    Layout.fillWidth: true
                    flat: true
                    label1.text: audioObject.name || audioObject.description
                    label1.elide: Text.ElideRight
                    label2.text: i18n("Recording stream • %1", audioObject.volume) + "%"
                    label2.wrapMode: Text.Wrap
                    template.content: RowLayout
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
                        Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 30
                        Layout.preferredWidth: Maui.Style.units.gridUnit * 30
                        spacing: Maui.Style.space.small
                        Slider
                        {
                            Layout.fillWidth: true
                            Layout.preferredWidth: Maui.Style.units.gridUnit * 18
                            Maui.Theme.highlightColor: audioObject.muted ? root.mutedVolumeBarColor : root.volumeBarColor
                            from: 0
                            to: 150
                            stepSize: 1
                            value: audioObject.volume
                            enabled: audioObject.hasVolume && audioObject.volumeWritable
                            onMoved: if (controller) controller.setVolume(audioObject.index, value)
                            onPressedChanged: if (!pressed && controller) controller.refresh()
                        }
                        ToolButton
                        {
                            icon.name: audioObject.muted ? "microphone-sensitivity-muted" : "audio-input-microphone"
                            display: ToolButton.IconOnly
                            checkable: false
                            onClicked: if (controller) controller.setSourceMuted(audioObject.index, !audioObject.muted)
                        }
                        ToolButton
                        {
                            icon.name: "edit-pin"
                            display: ToolButton.IconOnly
                            enabled: false
                            opacity: 0
                        }
                        ToolButton
                        {
                            icon.name: "view-hidden"
                            display: ToolButton.IconOnly
                            enabled: false
                            opacity: 0
                        }
                        }
                    }
                }
            Maui.SectionItem
            {
                Layout.fillWidth: true
                visible: !controller || (controller.playbackStreams.length === 0 && controller.captureStreams.length === 0)
                flat: true
                label1.text: i18n("No active application streams")
                label2.text: i18n("Applications will appear here while they use audio.")
                label2.wrapMode: Text.Wrap
            }
        }
    }
}
