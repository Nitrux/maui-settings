import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import org.mauikit.controls as Maui
import org.mauikit.filebrowsing as FB

Maui.ScrollColumn
{
    id: root
    readonly property var controller: (typeof mimeController !== "undefined" && mimeController) ? mimeController : null
    property string pendingRemoval: ""
    property bool editing: false

    function reloadSettings()
    {
        if (root.controller)
            root.controller.reload()
    }

    function editAssociation(mimeType, application)
    {
        root.editing = true
        _mimeTypeField.text = mimeType
        _applicationField.text = application
        _applicationField.forceActiveFocus()
        _associationDialog.open()
    }

    function clearEditor()
    {
        root.editing = false
        _mimeTypeField.clear()
        _applicationField.clear()
    }

    function addAssociation()
    {
        root.clearEditor()
        _associationDialog.open()
    }

    function applyAssociation()
    {
        if (!root.controller)
            return

        if (root.controller.setAssociation(_mimeTypeField.text, _applicationField.text))
            _associationDialog.close()
    }

    function pickApplication()
    {
        _applicationDialog.currentPath = FB.FM.homePath()
        _applicationDialog.browser.settings.viewType = FB.FMList.LIST_VIEW
        _applicationDialog.callback = (paths) =>
        {
            if (paths && paths.length)
                _applicationField.text = paths[0]
        }
        _applicationDialog.open()
    }

    anchors.fill: parent
    spacing: Maui.Style.space.big

    FB.FileDialog
    {
        id: _applicationDialog
        singleSelection: true
        searchBar: true
        mode: FB.FileDialog.Modes.Open
        currentPath: FB.FM.homePath()
    }

    Maui.InfoDialog
    {
        id: _removeDialog
        padding: 0
        spacing: Maui.Style.space.small
        Binding {
            target: _removeDialog.contentItem
            property: "rightPadding"
            value: Maui.Style.contentMargins + _removeDialog.contentItem.effectiveScrollBarWidth
        }
        Binding {
            target: _removeDialog.footer
            property: "padding"
            value: Maui.Style.contentMargins
        }
        width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
        height: parent ? Math.min(implicitHeight, parent.height - topMargin - bottomMargin) : implicitHeight
        title: i18n("Remove Association")
        Label
        {
            Layout.fillWidth: true
            text: i18n("Remove the user default for %1?", root.pendingRemoval)
            wrapMode: Text.WordWrap
        }

        standardButtons: Dialog.Cancel | Dialog.Apply
        property Action dialogCancelAction: Action
        {
            text: i18n("Cancel")
            onTriggered: _removeDialog.close()
        }
        property Action dialogApplyAction: Action
        {
            text: i18n("Remove")
            Maui.Controls.status: Maui.Controls.Negative
            onTriggered:
            {
                if (root.controller)
                    root.controller.removeAssociation(root.pendingRemoval)
                _removeDialog.close()
            }
        }
        onClosed: root.pendingRemoval = ""
        Component.onCompleted: {
            standardButton(Dialog.Cancel).action = _removeDialog.dialogCancelAction
            standardButton(Dialog.Cancel).text = Qt.binding(() => _removeDialog.dialogCancelAction.text)
            standardButton(Dialog.Cancel).enabled = Qt.binding(() => _removeDialog.dialogCancelAction.enabled)
            standardButton(Dialog.Apply).action = _removeDialog.dialogApplyAction
            standardButton(Dialog.Apply).text = Qt.binding(() => _removeDialog.dialogApplyAction.text)
            standardButton(Dialog.Apply).enabled = Qt.binding(() => _removeDialog.dialogApplyAction.enabled)
            standardButton(Dialog.Apply).Maui.Controls.status = Qt.binding(() => _removeDialog.dialogApplyAction.Maui.Controls.status)
        }
    }

    Maui.InfoDialog
    {
        id: _associationDialog
        padding: 0
        spacing: Maui.Style.space.small
        Binding {
            target: _associationDialog.contentItem
            property: "rightPadding"
            value: Maui.Style.contentMargins + _associationDialog.contentItem.effectiveScrollBarWidth
        }
        Binding {
            target: _associationDialog.footer
            property: "padding"
            value: Maui.Style.contentMargins
        }
        width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
        height: parent ? Math.min(implicitHeight, parent.height - topMargin - bottomMargin) : implicitHeight
        title: root.editing ? i18n("Modify Association") : i18n("Add Association")
        Maui.FlexSectionItem
        {
            leftPadding: 0
            rightPadding: 0
            Layout.fillWidth: true
            label1.text: i18n("MIME Type")
            enabled: !root.editing
            label2.text: i18n("For example: text/plain or x-scheme-handler/https.")

            TextField
            {
                id: _mimeTypeField
                Layout.fillWidth: true
                placeholderText: i18n("text/plain")
                enabled: !root.editing
                onAccepted: _applicationField.forceActiveFocus()
            }
        }

        Maui.FlexSectionItem
        {
            leftPadding: 0
            rightPadding: 0
            Layout.fillWidth: true
            label1.text: i18n("Desktop File or Executable")
            label2.text: i18n("Enter a desktop file ID or select an executable.")

            RowLayout
            {
                Layout.fillWidth: true

                TextField
                {
                    id: _applicationField
                    Layout.fillWidth: true
                    placeholderText: i18n("org.example.Application.desktop")
                    onAccepted: root.applyAssociation()
                }

                Button
                {
                    text: i18n("Choose")
                    onClicked: root.pickApplication()
                }
            }
        }

        standardButtons: Dialog.Cancel | Dialog.Apply
        property Action dialogCancelAction: Action
        {
            text: i18n("Cancel")
            onTriggered: _associationDialog.close()
        }
        property Action dialogApplyAction: Action
        {
            text: root.editing ? i18n("Apply") : i18n("Add")
            enabled: root.controller && _mimeTypeField.text.trim().length > 0 && _applicationField.text.trim().length > 0
            onTriggered: root.applyAssociation()
        }
        onClosed: root.clearEditor()
        Component.onCompleted: {
            standardButton(Dialog.Cancel).action = _associationDialog.dialogCancelAction
            standardButton(Dialog.Cancel).text = Qt.binding(() => _associationDialog.dialogCancelAction.text)
            standardButton(Dialog.Cancel).enabled = Qt.binding(() => _associationDialog.dialogCancelAction.enabled)
            standardButton(Dialog.Apply).action = _associationDialog.dialogApplyAction
            standardButton(Dialog.Apply).text = Qt.binding(() => _associationDialog.dialogApplyAction.text)
            standardButton(Dialog.Apply).enabled = Qt.binding(() => _associationDialog.dialogApplyAction.enabled)
        }
    }

    Maui.SectionHeader
    {
        Layout.fillWidth: true
        text1: i18n("MIME Defaults")
        text2: i18n("Manage the applications used to open MIME types and links.")
    }

    Rectangle
    {
        Layout.fillWidth: true
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.backgroundColor
        border.width: 1
        implicitHeight: _associationsLayout.implicitHeight + Maui.Style.contentMargins * 2

        ColumnLayout
        {
            id: _associationsLayout
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            spacing: Maui.Style.space.small

            Maui.SectionHeader
        {
            Layout.fillWidth: true
            text1: i18n("MIME Type Associations")
            text2: i18n("User-defined handlers.")
        }

        Repeater
        {
            model: root.controller ? root.controller.associations : []

            delegate: Maui.SectionItem
            {
                required property var modelData

                Layout.fillWidth: true
                flat: true
                label1.text: modelData.mimeType
                label1.elide: Text.ElideRight
                label1.wrapMode: Text.NoWrap
                label2.text: modelData.application
                label2.elide: Text.ElideRight
                label2.wrapMode: Text.NoWrap

                template.content: Row
                {
                    spacing: Maui.Style.space.tiny

                    ToolButton
                    {
                        icon.name: "document-edit"
                        display: ToolButton.IconOnly
                        ToolTip.visible: hovered
                        ToolTip.text: i18n("Edit association")
                        onClicked: root.editAssociation(modelData.mimeType, modelData.application)
                    }

                    ToolButton
                    {
                        icon.name: "edit-delete"
                        display: ToolButton.IconOnly
                        ToolTip.visible: hovered
                        ToolTip.text: i18n("Remove association")
                        onClicked:
                        {
                            root.pendingRemoval = modelData.mimeType
                            _removeDialog.open()
                        }
                    }
                }
            }
        }

        Maui.SectionItem
        {
            Layout.fillWidth: true
            visible: !root.controller || root.controller.associations.length === 0
            flat: true
            label1.text: i18n("No user-defined defaults")
            label2.text: i18n("Add an association below to create the Default Applications group.")
            template.iconSource: "documentinfo"
        }
        }
    }

    Rectangle
    {
        visible: root.controller && root.controller.errorMessage.length > 0
        Layout.fillWidth: true
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.negativeTextColor
        border.width: 1
        implicitHeight: _errorLayout.implicitHeight + Maui.Style.contentMargins * 2

        ColumnLayout
        {
            id: _errorLayout
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            spacing: Maui.Style.space.small

            Maui.SectionHeader
            {
                Layout.fillWidth: true
                text1: i18n("Could Not Update Defaults")
                text2: root.controller ? root.controller.errorMessage : ""
                template.iconSource: "dialog-error"
            }

            Button
            {
                Layout.alignment: Qt.AlignRight
                text: i18n("Dismiss")
                onClicked: root.controller.clearError()
            }
        }
    }

    Component.onCompleted: reloadSettings()
}
