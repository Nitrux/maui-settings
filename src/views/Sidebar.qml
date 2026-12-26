import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import org.mauikit.controls as Maui

Loader
{
    id: control
    asynchronous: false
    active: (control.enabled && control.visible) || item
    Keys.enabled: false
    focus: false

    required property string currentSection
    required property string filterQuery
    property var groups: []

    signal filterEdited(string text)
    signal sectionSelected(string section)

    readonly property string query: filterQuery.trim().toLowerCase()

    function matchesItem(entry)
    {
        return !query || entry.label.toLowerCase().includes(query)
            || (settingsSearchIndex[entry.section] || "").includes(query)
    }

    function visibleItemCount()
    {
        if (!query.length)
        {
            let total = 0
            for (let i = 0; i < control.groups.length; ++i)
                total += control.groups[i].items.length
            return total
        }

        let count = 0
        for (let i = 0; i < control.groups.length; ++i)
        {
            const group = control.groups[i]
            if (group.title.toLowerCase().includes(query))
            {
                count += group.items.length
                continue
            }

            for (let j = 0; j < group.items.length; ++j)
            {
                if (matchesItem(group.items[j]))
                    ++count
            }
        }
        return count
    }

    function groupVisible(group)
    {
        if (group.title.toLowerCase().includes(query))
            return true

        for (let i = 0; i < group.items.length; ++i)
        {
            if (matchesItem(group.items[i]))
                return true
        }

        return false
    }

    Component
    {
        id: generalGroupComponent
        GeneralGroup {}
    }

    Component
    {
        id: appearanceGroupComponent
        AppearanceGroup {}
    }

    Component
    {
        id: desktopShellGroupComponent
        DesktopShellGroup {}
    }

    Component
    {
        id: applicationsGroupComponent
        ApplicationsGroup {}
    }

    Component
    {
        id: connectivityGroupComponent
        ConnectivityGroup {}
    }

    Component
    {
        id: hardwareSoundGroupComponent
        HardwareSoundGroup {}
    }

    Component
    {
        id: securityLoginGroupComponent
        SecurityLoginGroup {}
    }

    Component.onCompleted:
    {
        groups = [
            generalGroupComponent.createObject(control),
            appearanceGroupComponent.createObject(control),
            desktopShellGroupComponent.createObject(control),
            applicationsGroupComponent.createObject(control),
            connectivityGroupComponent.createObject(control),
            hardwareSoundGroupComponent.createObject(control),
            securityLoginGroupComponent.createObject(control)
        ]
    }

    OpacityAnimator on opacity
    {
        from: 0
        to: 1
        duration: Maui.Style.units.longDuration
        running: control.status === Loader.Ready
    }

    sourceComponent: Item
    {
        anchors.fill: parent

        Pane
        {
            id: _sideBarPane
            anchors.fill: parent
            padding: 0
            focus: false
            clip: true
            Maui.Theme.colorSet: Maui.Theme.Window
            Maui.Theme.inherit: false

            background: Rectangle
            {
                color: Maui.Theme.alternateBackgroundColor
                radius: Maui.Style.radiusV
                border.color: Maui.Theme.backgroundColor
                border.width: 1
            }

            contentItem: ColumnLayout
            {
                anchors.fill: parent
                anchors.margins: Maui.Style.contentMargins
                spacing: Maui.Style.space.small

                Maui.SearchField
                {
                    Layout.fillWidth: true
                    placeholderText: i18n("Filter modules")
                    icon.source: "view-filter"
                    text: control.filterQuery
                    onTextEdited: control.filterEdited(text)
                    onCleared: control.filterEdited("")
                }

                ScrollView
                {
                    id: _scrollView
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    focus: false
                    padding: 0
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    ScrollBar.vertical.policy: ScrollBar.AlwaysOff

                    ColumnLayout
                    {
                        width: _scrollView.availableWidth
                        spacing: Maui.Style.space.medium

                        Repeater
                        {
                            model: control.groups

                            delegate: ColumnLayout
                            {
                                id: groupDelegate
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: Maui.Style.space.small
                                visible: control.groupVisible(modelData)

                                Maui.SectionHeader
                                {
                                    Layout.fillWidth: true
                                    text1: modelData.title
                                    label1.font.weight: Font.Bold
                                    label1.font.pixelSize: 14
                                    label2.visible: false
                                }

                                ColumnLayout
                                {
                                    Layout.fillWidth: true
                                    spacing: Maui.Style.space.small

                                    Repeater
                                    {
                                        model: modelData.items

                                        delegate: Maui.ListDelegate
                                        {
                                            required property var modelData
                                            readonly property bool shown: groupDelegate.modelData.title.toLowerCase().includes(control.query) || control.matchesItem(modelData)
                                            Layout.fillWidth: true
                                            visible: shown
                                            enabled: shown
                                            iconSize: Maui.Style.iconSize
                                            iconVisible: true
                                            label: modelData.label
                                            iconName: modelData.icon
                                            isCurrentItem: modelData.section === control.currentSection

                                            onClicked:
                                            {
                                                control.sectionSelected(modelData.section)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
