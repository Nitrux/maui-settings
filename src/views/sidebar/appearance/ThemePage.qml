import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import org.mauikit.controls as Maui
import org.mauikit.filebrowsing as FB

Maui.ScrollColumn
{
    id: root
    readonly property var theme: (typeof themeInfo !== "undefined" && themeInfo) ? themeInfo : null
    readonly property var kde: (typeof kdeGlobalsInfo !== "undefined" && kdeGlobalsInfo) ? kdeGlobalsInfo : null
    readonly property var gtk: (typeof gtkSettingsInfo !== "undefined" && gtkSettingsInfo) ? gtkSettingsInfo : null
    readonly property var wallpaperColors: (typeof wallpaperColorsController !== "undefined" && wallpaperColorsController) ? wallpaperColorsController : null
    readonly property bool vicinaeAvailable: root.wallpaperColors !== null && root.wallpaperColors.vicinaeAvailable
    readonly property var hypr: (typeof hyprlandInfo !== "undefined" && hyprlandInfo) ? hyprlandInfo : null

    property int stagedStyleType: 0
    property string stagedAccentColor: "#26c6da"
    property string stagedWindowControlsTheme: "Nitrux"
    property bool stagedEnableCSD: false
    property bool stagedAdaptiveColorSchemeEnabled: false
    property bool stagedVicinaeSynchronizationEnabled: false
    property bool stagedEnableEffects: false
    property bool stagedAllowCustomStyling: false
    property int stagedBorderRadius: 0
    property int stagedWindowRounding: 16
    property bool stagedRoundingFollowsMauiKit: true
    property bool stagedBorderColorsFollowTheme: true
    property int stagedIconSize: 16
    property int stagedPaddingSize: 0
    property int stagedMarginSize: 0
    property int stagedSpacingSize: 0
    property string stagedWidgetStyle: ""
    property string stagedGtkTheme: ""
    property string stagedGtkIconTheme: ""
    property string stagedGtkCursorTheme: ""
    property string stagedGtkFont: ""
    property int stagedGtkCursorSize: 24
    property string stagedGtkColorScheme: "default"
    property bool stagedGtkEventSounds: true
    property bool stagedGtkInputFeedbackSounds: false
    property string stagedGtkFontHinting: "medium"
    property string stagedGtkFontAntialiasing: "grayscale"
    property string stagedGtkFontRgbaOrder: "rgb"
    property double stagedGtkTextScalingFactor: 1.0
    property string stagedIconTheme: ""
    property string stagedCursorTheme: ""
    property int stagedKdeCursorSize: 24
    property bool stagedShowIconsInMenus: true
    property string stagedKdeFontHinting: "slight"
    property string stagedKdeFontAntialiasing: "grayscale"
    property string stagedKdeFontRgbaOrder: "rgb"
    property string stagedColorScheme: ""
    property string stagedDefaultFont: ""
    property string stagedMenuFont: ""
    property string stagedToolBarFont: ""
    property string stagedSmallFont: ""
    property string stagedMonospaceFont: ""
    readonly property var kdeDefaultValues: root.kde ? root.kde.defaultSettings() : ({})
    readonly property var gtkDefaultValues: root.gtk ? root.gtk.defaultSettings() : ({})
    readonly property bool resetAvailable: root.settingsNeedReset()
    property string fontDialogSettingName: ""
    property font fontDialogFont

    function reloadSettings()
    {
        if (kde)
            kde.reload()

        if (hypr)
        {
            hypr.reload()
            stagedBorderColorsFollowTheme = hypr.borderColorsFollowTheme
            stagedRoundingFollowsMauiKit = hypr.roundingFollowsMauiKit
            stagedWindowRounding = hypr.rounding
        }

        if (theme)
        {
            stagedStyleType = theme.styleType
            stagedAccentColor = String(theme.accentColor)
            stagedWindowControlsTheme = theme.windowControlsTheme
            stagedEnableCSD = theme.enableCSD
            stagedAdaptiveColorSchemeEnabled = theme.adaptiveColorSchemeEnabled
            stagedEnableEffects = theme.enableEffects
            stagedAllowCustomStyling = theme.allowCustomStyling
            stagedBorderRadius = theme.borderRadius
            stagedWindowRounding = stagedRoundingFollowsMauiKit ? windowRoundingForBorderRadius(stagedBorderRadius) : stagedWindowRounding
            stagedIconSize = theme.iconSize
            stagedPaddingSize = theme.paddingSize
            stagedMarginSize = theme.marginSize
            stagedSpacingSize = theme.spacingSize
        }

        if (wallpaperColors)
            stagedVicinaeSynchronizationEnabled = wallpaperColors.vicinaeSynchronizationEnabled

        if (kde)
        {
            stagedWidgetStyle = kde.widgetStyle
            stagedIconTheme = kde.iconTheme
            stagedCursorTheme = kde.cursorTheme
            stagedKdeCursorSize = kde.cursorSize
            stagedShowIconsInMenus = kde.showIconsInMenus
            stagedKdeFontHinting = kde.fontHinting
            stagedKdeFontAntialiasing = kde.fontAntialiasing
            stagedKdeFontRgbaOrder = kde.fontRgbaOrder
            stagedColorScheme = kde.colorScheme
            stagedDefaultFont = kde.defaultFont
            stagedMenuFont = kde.menuFont
            stagedToolBarFont = kde.toolBarFont
            stagedSmallFont = kde.smallFont
            stagedMonospaceFont = kde.monospaceFont
        }

        if (gtk)
        {
            gtk.reload()
            stagedGtkTheme = gtk.theme
            stagedGtkIconTheme = gtk.iconTheme
            stagedGtkCursorTheme = gtk.cursorTheme
            stagedGtkFont = gtk.font
            stagedGtkCursorSize = gtk.cursorSize
            stagedGtkColorScheme = gtk.colorScheme
            stagedGtkEventSounds = gtk.eventSounds
            stagedGtkInputFeedbackSounds = gtk.inputFeedbackSounds
            stagedGtkFontHinting = gtk.fontHinting
            stagedGtkFontAntialiasing = gtk.fontAntialiasing
            stagedGtkFontRgbaOrder = gtk.fontRgbaOrder
            stagedGtkTextScalingFactor = gtk.textScalingFactor
        }
    }

    function defaultString(values, key)
    {
        return values[key] === undefined || values[key] === null ? "" : String(values[key])
    }

    function defaultNumber(values, key, fallback)
    {
        const value = Number(values[key])
        return isNaN(value) ? fallback : value
    }

    function settingsNeedReset()
    {
        if (root.theme && (stagedStyleType !== 3
            || String(stagedAccentColor).toLowerCase() !== "#26c6da"
            || stagedWindowControlsTheme !== "Nitrux"
            || !stagedEnableCSD
            || stagedAdaptiveColorSchemeEnabled
            || !stagedEnableEffects
            || stagedAllowCustomStyling
            || stagedBorderRadius !== 6
            || stagedIconSize !== 16
            || stagedPaddingSize !== 6
            || stagedMarginSize !== 6
            || stagedSpacingSize !== 6))
            return true

        if (root.kde && (stagedWidgetStyle !== root.defaultString(root.kdeDefaultValues, "widgetStyle")
            || stagedColorScheme !== root.defaultString(root.kdeDefaultValues, "colorScheme")
            || stagedIconTheme !== root.defaultString(root.kdeDefaultValues, "iconTheme")
            || stagedCursorTheme !== root.defaultString(root.kdeDefaultValues, "cursorTheme")
            || stagedKdeCursorSize !== root.defaultNumber(root.kdeDefaultValues, "cursorSize", 24)
            || stagedShowIconsInMenus !== Boolean(root.kdeDefaultValues.showIconsInMenus)
            || stagedKdeFontHinting !== root.defaultString(root.kdeDefaultValues, "fontHinting")
            || stagedKdeFontAntialiasing !== root.defaultString(root.kdeDefaultValues, "fontAntialiasing")
            || stagedKdeFontRgbaOrder !== root.defaultString(root.kdeDefaultValues, "fontRgbaOrder")
            || stagedDefaultFont !== root.defaultString(root.kdeDefaultValues, "defaultFont")
            || stagedMenuFont !== root.defaultString(root.kdeDefaultValues, "menuFont")
            || stagedToolBarFont !== root.defaultString(root.kdeDefaultValues, "toolBarFont")
            || stagedSmallFont !== root.defaultString(root.kdeDefaultValues, "smallFont")
            || stagedMonospaceFont !== root.defaultString(root.kdeDefaultValues, "monospaceFont")))
            return true

        if (root.gtk && (stagedGtkTheme !== root.defaultString(root.gtkDefaultValues, "theme")
            || stagedGtkIconTheme !== root.defaultString(root.gtkDefaultValues, "iconTheme")
            || stagedGtkCursorTheme !== root.defaultString(root.gtkDefaultValues, "cursorTheme")
            || stagedGtkFont !== root.defaultString(root.gtkDefaultValues, "font")
            || stagedGtkCursorSize !== root.defaultNumber(root.gtkDefaultValues, "cursorSize", 24)
            || stagedGtkColorScheme !== root.defaultString(root.gtkDefaultValues, "colorScheme")
            || stagedGtkEventSounds !== Boolean(root.gtkDefaultValues.eventSounds)
            || stagedGtkInputFeedbackSounds !== Boolean(root.gtkDefaultValues.inputFeedbackSounds)
            || stagedGtkFontHinting !== root.defaultString(root.gtkDefaultValues, "fontHinting")
            || stagedGtkFontAntialiasing !== root.defaultString(root.gtkDefaultValues, "fontAntialiasing")
            || stagedGtkFontRgbaOrder !== root.defaultString(root.gtkDefaultValues, "fontRgbaOrder")
            || Math.abs(stagedGtkTextScalingFactor - root.defaultNumber(root.gtkDefaultValues, "textScalingFactor", 1.0)) > 0.0001))
            return true

        if (root.hypr && root.hypr.available && (root.hypr.borderSize !== 1
            || root.hypr.borderGradientAngle !== 45
            || root.hypr.rounding !== root.windowRoundingForBorderRadius(6)
            || !stagedRoundingFollowsMauiKit
            || !stagedBorderColorsFollowTheme))
            return true

        return root.theme !== null || root.kde !== null || root.gtk !== null || root.hypr !== null || root.wallpaperColors !== null
            ? stagedAdaptiveColorSchemeEnabled || stagedVicinaeSynchronizationEnabled
            : false
    }

    function resetSettings()
    {
        if (root.theme)
        {
            stagedStyleType = 3
            stagedAccentColor = "#26c6da"
            stagedWindowControlsTheme = "Nitrux"
            stagedEnableCSD = true
            stagedAdaptiveColorSchemeEnabled = false
            stagedEnableEffects = true
            stagedAllowCustomStyling = false
            stagedBorderRadius = 6
            stagedIconSize = 16
            stagedPaddingSize = 6
            stagedMarginSize = 6
            stagedSpacingSize = 6
        }

        if (root.kde)
        {
            stagedWidgetStyle = root.defaultString(root.kdeDefaultValues, "widgetStyle")
            stagedIconTheme = root.defaultString(root.kdeDefaultValues, "iconTheme")
            stagedCursorTheme = root.defaultString(root.kdeDefaultValues, "cursorTheme")
            stagedKdeCursorSize = root.defaultNumber(root.kdeDefaultValues, "cursorSize", 24)
            stagedShowIconsInMenus = Boolean(root.kdeDefaultValues.showIconsInMenus)
            stagedKdeFontHinting = root.defaultString(root.kdeDefaultValues, "fontHinting")
            stagedKdeFontAntialiasing = root.defaultString(root.kdeDefaultValues, "fontAntialiasing")
            stagedKdeFontRgbaOrder = root.defaultString(root.kdeDefaultValues, "fontRgbaOrder")
            stagedColorScheme = root.defaultString(root.kdeDefaultValues, "colorScheme")
            stagedDefaultFont = root.defaultString(root.kdeDefaultValues, "defaultFont")
            stagedMenuFont = root.defaultString(root.kdeDefaultValues, "menuFont")
            stagedToolBarFont = root.defaultString(root.kdeDefaultValues, "toolBarFont")
            stagedSmallFont = root.defaultString(root.kdeDefaultValues, "smallFont")
            stagedMonospaceFont = root.defaultString(root.kdeDefaultValues, "monospaceFont")
        }

        if (root.gtk)
        {
            stagedGtkTheme = root.defaultString(root.gtkDefaultValues, "theme")
            stagedGtkIconTheme = root.defaultString(root.gtkDefaultValues, "iconTheme")
            stagedGtkCursorTheme = root.defaultString(root.gtkDefaultValues, "cursorTheme")
            stagedGtkFont = root.defaultString(root.gtkDefaultValues, "font")
            stagedGtkCursorSize = root.defaultNumber(root.gtkDefaultValues, "cursorSize", 24)
            stagedGtkColorScheme = root.defaultString(root.gtkDefaultValues, "colorScheme")
            stagedGtkEventSounds = Boolean(root.gtkDefaultValues.eventSounds)
            stagedGtkInputFeedbackSounds = Boolean(root.gtkDefaultValues.inputFeedbackSounds)
            stagedGtkFontHinting = root.defaultString(root.gtkDefaultValues, "fontHinting")
            stagedGtkFontAntialiasing = root.defaultString(root.gtkDefaultValues, "fontAntialiasing")
            stagedGtkFontRgbaOrder = root.defaultString(root.gtkDefaultValues, "fontRgbaOrder")
            stagedGtkTextScalingFactor = root.defaultNumber(root.gtkDefaultValues, "textScalingFactor", 1.0)
        }

        if (root.wallpaperColors)
            stagedVicinaeSynchronizationEnabled = false

        stagedRoundingFollowsMauiKit = true
        stagedBorderColorsFollowTheme = true
        stagedWindowRounding = root.windowRoundingForBorderRadius(stagedBorderRadius)

        if (root.hypr)
        {
            root.hypr.borderSize = 1
            root.hypr.borderGradientAngle = 45
            root.hypr.rounding = stagedWindowRounding
            root.hypr.activeBorderColorStart = "rgba(33ccffee)"
            root.hypr.activeBorderColorEnd = "rgba(00ff99ee)"
            root.hypr.inactiveBorderColor = "rgba(595959aa)"
        }
    }

    function saveSettings()
    {
        let kdeSaved = true

        if (theme)
        {
            theme.styleType = stagedStyleType
            theme.accentColor = stagedAccentColor
            theme.windowControlsTheme = stagedWindowControlsTheme
            theme.enableCSD = (hypr && !hypr.tilingEnabled) || stagedEnableCSD
            theme.adaptiveColorSchemeEnabled = stagedAdaptiveColorSchemeEnabled
            theme.enableEffects = stagedEnableEffects
            theme.allowCustomStyling = stagedAllowCustomStyling
            theme.borderRadius = stagedBorderRadius
            theme.iconSize = stagedIconSize
            theme.paddingSize = stagedPaddingSize
            theme.marginSize = stagedMarginSize
            theme.spacingSize = stagedSpacingSize
        }

        if (kde)
        {
            kde.widgetStyle = stagedWidgetStyle
            kde.iconTheme = stagedIconTheme
            kde.cursorTheme = stagedCursorTheme
            kde.cursorSize = stagedKdeCursorSize
            kde.showIconsInMenus = stagedShowIconsInMenus
            kde.fontHinting = stagedKdeFontHinting
            kde.fontAntialiasing = stagedKdeFontAntialiasing
            kde.fontRgbaOrder = stagedKdeFontRgbaOrder
            kde.colorScheme = stagedColorScheme
            kde.defaultFont = stagedDefaultFont
            kde.menuFont = stagedMenuFont
            kde.toolBarFont = stagedToolBarFont
            kde.smallFont = stagedSmallFont
            kde.monospaceFont = stagedMonospaceFont
            kdeSaved = kde.save()
        }

        if (hypr)
        {
            hypr.roundingFollowsMauiKit = stagedRoundingFollowsMauiKit
            hypr.rounding = stagedRoundingFollowsMauiKit ? windowRoundingForBorderRadius(stagedBorderRadius) : stagedWindowRounding
            hypr.borderColorsFollowTheme = stagedBorderColorsFollowTheme
            if (stagedBorderColorsFollowTheme)
            {
                hypr.activeBorderColorStart = themeBorderStartColor()
                hypr.activeBorderColorEnd = themeBorderEndColor()
                hypr.inactiveBorderColor = themeInactiveBorderColor()
            }
            hypr.save()
        }

        if (wallpaperColors)
        {
            wallpaperColors.kdeSynchronizationEnabled = stagedAdaptiveColorSchemeEnabled
            wallpaperColors.vicinaeSynchronizationEnabled = stagedVicinaeSynchronizationEnabled
            if (stagedAdaptiveColorSchemeEnabled || stagedVicinaeSynchronizationEnabled)
                wallpaperColors.synchronize()
        }

        if (kde && kdeSaved)
            kde.synchronizeGreeter()

        if (gtk)
        {
            gtk.theme = stagedGtkTheme
            gtk.iconTheme = stagedGtkIconTheme
            gtk.cursorTheme = stagedGtkCursorTheme
            gtk.font = stagedGtkFont
            gtk.cursorSize = stagedGtkCursorSize
            gtk.colorScheme = stagedGtkColorScheme
            gtk.eventSounds = stagedGtkEventSounds
            gtk.inputFeedbackSounds = stagedGtkInputFeedbackSounds
            gtk.fontHinting = stagedGtkFontHinting
            gtk.fontAntialiasing = stagedGtkFontAntialiasing
            gtk.fontRgbaOrder = stagedGtkFontRgbaOrder
            gtk.textScalingFactor = stagedGtkTextScalingFactor
            gtk.save()
        }
    }

    property var styleTypes: [
        i18n("Light"),
        i18n("Dark"),
        i18n("Adaptive"),
        i18n("Auto"),
        i18n("True Black"),
        i18n("Inverted")
    ]

    property var styleTypeValues: [0, 1, 2, 3, 4, 5]

    property var gtkColorSchemes: [i18n("Default"), i18n("Prefer dark"), i18n("Prefer light")]
    property var gtkColorSchemeValues: ["default", "prefer-dark", "prefer-light"]
    property var gtkHintingValues: ["none", "slight", "medium", "full"]
    property var gtkAntialiasingValues: ["none", "grayscale", "rgba"]
    property var gtkRgbaValues: ["none", "rgb", "bgr", "vrgb", "vbgr"]
    property var kdeAntialiasingValues: ["none", "grayscale"]

    property var windowControlsThemes: [
        "Arena",
        "Breeze",
        "Cadium",
        "CadiumGloss",
        "Default",
        "Lucid",
        "Nitrux",
        "OSX",
        "Plastico",
        "Windows",
        "Gnome",
        "Android"
    ]

    function indexForValue(model, value)
    {
        for (let i = 0; i < model.length; ++i)
        {
            if (model[i] === value)
                return i
        }

        return 0
    }

    function indexFor(model, value)
    {
        return indexForString(model, value)
    }

    function indexForString(model, value)
    {
        const needle = (value || "").trim()
        for (let i = 0; i < model.length; ++i)
        {
            if (String(model[i]).trim() === needle)
                return i
        }

        return needle.length ? 0 : -1
    }

    function themeStyleType()
    {
        return stagedStyleType
    }

    function themeStyleTypeIndex()
    {
        return indexForValue(styleTypeValues, themeStyleType())
    }

    function themeAccentColor()
    {
        return stagedAccentColor
    }

    function accentColorVisible()
    {
        return themeStyleType() === 0 || themeStyleType() === 1
    }

    function themeWindowControlsTheme()
    {
        return stagedWindowControlsTheme
    }

    function windowControlsThemeModel()
    {
        const current = themeWindowControlsTheme()
        if (!current || windowControlsThemes.indexOf(current) !== -1)
            return windowControlsThemes

        return [current].concat(windowControlsThemes)
    }

    function windowControlsThemeIndex()
    {
        return indexForString(windowControlsThemeModel(), themeWindowControlsTheme())
    }

    function themeEnabled(propertyName)
    {
        return propertyName === "enableCSD" ? stagedEnableCSD : propertyName === "enableEffects" ? stagedEnableEffects : stagedAllowCustomStyling
    }

    function themeNumber(propertyName, fallback)
    {
        return propertyName === "borderRadius" ? stagedBorderRadius : propertyName === "iconSize" ? stagedIconSize : propertyName === "paddingSize" ? stagedPaddingSize : propertyName === "marginSize" ? stagedMarginSize : propertyName === "spacingSize" ? stagedSpacingSize : fallback
    }


    function windowRoundingForBorderRadius(value)
    {
        return Math.round(Number(value) * 16 / 12)
    }

    function colorChannel(value)
    {
        const channel = Math.max(0, Math.min(255, Math.round(Number(value) * 255)))
        const hex = channel.toString(16)
        return hex.length === 1 ? "0" + hex : hex
    }

    function colorToRgba(color, alpha)
    {
        return "rgba(" + colorChannel(color.r) + colorChannel(color.g) + colorChannel(color.b) + alpha + ")"
    }

    function themeBorderStartColor()
    {
        return colorToRgba(Maui.Theme.highlightColor, "ff")
    }

    function themeBorderEndColor()
    {
        return colorToRgba(Qt.lighter(Maui.Theme.highlightColor, 120), "ff")
    }

    function themeInactiveBorderColor()
    {
        return colorToRgba(Maui.Theme.disabledTextColor, "aa")
    }

    function rgbaToHex(value, fallback)
    {
        const match = String(value).trim().match(/^rgba\(([0-9a-fA-F]{8})\)$/)
        return match ? "#" + match[1].slice(0, 6) : (fallback || "#26c6da")
    }

    function rgbaAlpha(value)
    {
        const match = String(value).trim().match(/^rgba\(([0-9a-fA-F]{8})\)$/)
        return match ? match[1].slice(6, 8) : "ff"
    }

    function hexToRgba(value, source)
    {
        const normalized = String(value).trim().replace("#", "")
        return /^[0-9a-fA-F]{6}$/.test(normalized)
            ? "rgba(" + normalized + root.rgbaAlpha(source) + ")"
            : source
    }

    function borderStartColor()
    {
        return stagedBorderColorsFollowTheme ? themeBorderStartColor() : (hypr ? hypr.activeBorderColorStart : themeBorderStartColor())
    }

    function borderEndColor()
    {
        return stagedBorderColorsFollowTheme ? themeBorderEndColor() : (hypr ? hypr.activeBorderColorEnd : themeBorderEndColor())
    }

    function inactiveBorderColor()
    {
        return stagedBorderColorsFollowTheme ? themeInactiveBorderColor() : (hypr ? hypr.inactiveBorderColor : themeInactiveBorderColor())
    }

    function borderColorsEqual()
    {
        return rgbaToHex(borderStartColor()).toLowerCase() === rgbaToHex(borderEndColor()).toLowerCase()
    }

    function kdeString(propertyName, fallback)
    {
        return propertyName === "widgetStyle" ? stagedWidgetStyle : propertyName === "iconTheme" ? stagedIconTheme : propertyName === "colorScheme" ? stagedColorScheme : propertyName === "defaultFont" ? stagedDefaultFont : propertyName === "menuFont" ? stagedMenuFont : propertyName === "toolBarFont" ? stagedToolBarFont : propertyName === "smallFont" ? stagedSmallFont : propertyName === "monospaceFont" ? stagedMonospaceFont : fallback
    }

    function colorSchemeModel()
    {
        const schemes = kde ? kde.colorSchemes.slice() : []
        if (stagedAdaptiveColorSchemeEnabled && schemes.indexOf("Maui Wallpaper") === -1)
            schemes.push("Maui Wallpaper")
        return schemes
    }

    function colorSchemeSelection()
    {
        return stagedAdaptiveColorSchemeEnabled ? "Maui Wallpaper" : kdeString("colorScheme", "")
    }

    function setStagedFont(settingName, font)
    {
        const value = settingName === "gtkFont" && gtk ? gtk.fontToString(font) : kde.fontToString(font)
        switch (settingName)
        {
        case "defaultFont":
            stagedDefaultFont = value
            break
        case "menuFont":
            stagedMenuFont = value
            break
        case "toolBarFont":
            stagedToolBarFont = value
            break
        case "smallFont":
            stagedSmallFont = value
            break
        case "monospaceFont":
            stagedMonospaceFont = value
            break
        case "gtkFont":
            stagedGtkFont = value
            break
        }
    }

    FB.FileDialog {
        id: themeChooser
        property string kind
        property bool installing: false
        browser.settings.filters: kind === "color" ? ["*.colors"] : []
        singleSelection: true
        mode: FB.FileDialog.Modes.Open
        currentPath: FB.FM.homePath()

        function choose(type) {
            kind = type
            open()
        }

        onFinished: (urls) => {
            if (urls.length && root.kde) {
                installing = true
                root.kde.importTheme(urls[0], kind)
            }
        }
    }

    Connections {
        target: themeChooser.browser.view?.browser ?? null
        function onItemsSelected(indexes) {
            if (!themeChooser.opened || indexes.length !== 1)
                return
            const item = themeChooser.browser.currentFMModel.get(indexes[0])
            const path = String(item?.path ?? "")
            if (item && item.isdir !== "true" && path.toLowerCase().endsWith(themeChooser.kind === "color" ? ".colors" : ".tar.xz")
                    && !themeChooser.selectionBar.contains(path))
                themeChooser.selectionBar.append(path, item)
        }
    }

    Connections {
        target: root.kde
        function onThemeImported(success) {
            themeChooser.installing = false
            if (!success)
                Maui.App.rootComponent.notify("dialog-error", i18n("Installation failed"),
                                              i18n("Check the selected files and make sure the destination does not already exist."))
            else {
                if (root.gtk && themeChooser.kind !== "font" && themeChooser.kind !== "color")
                    root.gtk.reload()
                Maui.App.rootComponent.notify("dialog-ok", i18n("Installation successful"),
                                              themeChooser.kind === "font" ? i18n("Fonts installed.") : i18n("Theme installed."))
            }
        }
    }

    function deleteTheme(controller, key, label) {
        if (!controller.trashTheme(key)) {
            Maui.App.rootComponent.notify("dialog-error", i18n("Delete"), i18n("Could not move %1 to the Trash.", label))
            return
        }
        if (key.startsWith("icon:") || key.startsWith("cursor:") || key.startsWith("gtk:"))
            Maui.App.rootComponent.notify("dialog-ok", i18n("Theme removed"), i18n("Moved %1 to the Trash.", label))
        if (root.kde)
            root.kde.reload()
        if (root.gtk)
            root.gtk.reload()
    }

    function openFontDialog(settingName, value)
    {
        if (!kde)
            return

        fontDialogSettingName = settingName
        fontDialogFont = kde.fontFromString(value || "")
        _fontPickerDialogLoader.active = false
        _fontPickerDialogLoader.active = true
    }

    Connections
    {
        target: root.theme
        function onEnableCSDChanged() {
            root.stagedEnableCSD = root.theme.enableCSD
        }
    }

    Component.onCompleted: reloadSettings()

    anchors.fill: parent
    spacing: Maui.Style.space.big

    Maui.SectionHeader
    {
        Layout.fillWidth: true
        text1: i18n("Theme")
        text2: i18n("Configure MauiKit and desktop integration.")
    }

    Rectangle
    {
        Layout.fillWidth: true
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.backgroundColor
        border.width: 1
        implicitHeight: _mauiThemeLayout.implicitHeight + Maui.Style.contentMargins * 2

        ColumnLayout
        {
            id: _mauiThemeLayout
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            spacing: Maui.Style.space.small

            Maui.SectionHeader
            {
                Layout.fillWidth: true
                text1: i18n("MauiKit Theme")
                text2: i18n("These values affect MauiKit apps and define the window radius below.")
                label2.wrapMode: Text.Wrap
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Style type")
                enabled: theme !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Light, dark, adaptive, auto, true black, or inverted.")
                label2.wrapMode: Text.Wrap

                template.content: ComboBox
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 12
                    model: styleTypes
                    currentIndex: themeStyleTypeIndex()
                    enabled: theme !== null
                    onActivated:
                    {
                        root.stagedStyleType = styleTypeValues[currentIndex]
                    }
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Use wallpaper colors")
                enabled: theme !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Derive the full MauiKit palette from the selected wallpaper.")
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
                    checked: stagedAdaptiveColorSchemeEnabled
                    enabled: theme !== null
                    onToggled: root.stagedAdaptiveColorSchemeEnabled = checked
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                visible: accentColorVisible()
                label1.text: i18n("MauiKit accent override")
                enabled: theme !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Overrides the MauiKit highlight color in Light and Dark modes only.")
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18
                    spacing: Maui.Style.space.small

                    Rectangle
                    {
                        Layout.preferredWidth: Maui.Style.units.gridUnit * 2
                        Layout.preferredHeight: Maui.Style.units.gridUnit * 2
                        radius: width / 2
                        border.color: Maui.Theme.backgroundColor
                        border.width: 1
                        color: themeAccentColor()
                    }

                    TextField
                    {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: Maui.Style.units.gridUnit * 12
                        text: themeAccentColor()
                        placeholderText: "#26c6da"
                        enabled: theme !== null
                        onEditingFinished:
                        {
                            root.stagedAccentColor = text.trim()
                        }
                    }
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Window controls theme")
                enabled: theme !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Theme used for MauiKit client-side decoration buttons.")
                label2.wrapMode: Text.Wrap

                template.content: ComboBox
                {
                    popupScrollBar: true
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 12
                    model: windowControlsThemeModel()
                    currentIndex: windowControlsThemeIndex()
                    enabled: theme !== null
                    onActivated:
                    {
                        root.stagedWindowControlsTheme = currentText.trim()
                    }
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Enable CSD")
                enabled: theme !== null && (!root.hypr || root.hypr.tilingEnabled)
                label1.elide: Text.ElideRight
                label2.text: i18n("Use client-side decorations for applications.")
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
                    checked: (root.hypr && !root.hypr.tilingEnabled) || themeEnabled("enableCSD")
                    enabled: theme !== null && (!root.hypr || root.hypr.tilingEnabled)
                    onToggled:
                    {
                        if (!enabled)
                        {
                            checked = Qt.binding(() => (root.hypr && !root.hypr.tilingEnabled) || root.themeEnabled("enableCSD"))
                            return
                        }
                        root.stagedEnableCSD = checked
                    }
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Enable effects")
                enabled: theme !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Allow visual effects such as blur and animations.")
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
                    checked: themeEnabled("enableEffects")
                    enabled: theme !== null
                    onToggled:
                    {
                        root.stagedEnableEffects = checked
                    }
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Allow custom styling")
                enabled: theme !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Permit third-party Qt Quick Controls styles to opt in.")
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
                    checked: themeEnabled("allowCustomStyling")
                    enabled: theme !== null
                    onToggled:
                    {
                        root.stagedAllowCustomStyling = checked
                    }
                }
            }
            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("MauiKit border radius")
                enabled: theme !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Corner radius for surfaces and controls.")
                label2.wrapMode: Text.Wrap

                template.content: SpinBox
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 8
                    from: 0
                    to: 64
                    value: themeNumber("borderRadius", 0)
                    enabled: theme !== null
                    onValueModified:
                    {
                        root.stagedBorderRadius = value
                        if (root.stagedRoundingFollowsMauiKit)
                            root.stagedWindowRounding = root.windowRoundingForBorderRadius(value)
                    }
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Icon size")
                enabled: theme !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Preferred icon size in controls and menus.")
                label2.wrapMode: Text.Wrap

                template.content: SpinBox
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 8
                    from: 8
                    to: 64
                    value: themeNumber("iconSize", 16)
                    enabled: theme !== null
                    onValueModified:
                    {
                        root.stagedIconSize = value
                    }
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Padding")
                enabled: theme !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Internal padding used by controls.")
                label2.wrapMode: Text.Wrap

                template.content: SpinBox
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 8
                    from: 0
                    to: 32
                    value: themeNumber("paddingSize", 0)
                    enabled: theme !== null
                    onValueModified:
                    {
                        root.stagedPaddingSize = value
                    }
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Margin")
                enabled: theme !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Margins used around views and sections.")
                label2.wrapMode: Text.Wrap

                template.content: SpinBox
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 8
                    from: 0
                    to: 32
                    value: themeNumber("marginSize", 0)
                    enabled: theme !== null
                    onValueModified:
                    {
                        root.stagedMarginSize = value
                    }
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Spacing")
                enabled: theme !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Spacing used between elements in layouts.")
                label2.wrapMode: Text.Wrap

                template.content: SpinBox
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 8
                    from: 0
                    to: 32
                    value: themeNumber("spacingSize", 0)
                    enabled: theme !== null
                    onValueModified:
                    {
                        root.stagedSpacingSize = value
                    }
                }
            }
        }
    }

    Rectangle
    {
        Layout.fillWidth: true
        enabled: root.hypr ? root.hypr.available : false
        color: Window.window?.cardColor(this) ?? Maui.Theme.alternateBackgroundColor
        radius: Maui.Style.radiusV
        border.color: Maui.Theme.backgroundColor
        border.width: 1
        implicitHeight: _windowAppearanceLayout.implicitHeight + Maui.Style.contentMargins * 2

        ColumnLayout
        {
            id: _windowAppearanceLayout
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            spacing: Maui.Style.space.small

            Maui.SectionHeader
            {
                Layout.fillWidth: true
                text1: i18n("Window Appearance")
                text2: i18n("Configure the appearance of windows in Hyprland.")
                label2.wrapMode: Text.Wrap
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Border size")
                enabled: root.hypr !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Width of the border around focused windows in pixels.")
                label2.wrapMode: Text.Wrap
                template.content: SpinBox
                {
                    property Item wideParent
                    property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)
                    function updateResponsiveParent() { if (wideParent && responsiveSectionItem) parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent }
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 8
                    from: 0
                    to: 16
                    value: root.hypr ? root.hypr.borderSize : 1
                    enabled: root.hypr !== null
                    onValueModified: if (root.hypr) root.hypr.borderSize = value
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Sync border colors with theme")
                enabled: root.hypr !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Keep the active border colors synchronized with the current color scheme.")
                label2.wrapMode: Text.Wrap
                template.content: Switch
                {
                    property Item wideParent
                    property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)
                    function updateResponsiveParent() { if (wideParent && responsiveSectionItem) parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent }
                    onResponsiveNarrowChanged: updateResponsiveParent()
                    Component.onCompleted:
                    {
                        const originalParent = parent
                        responsiveSectionItem = originalParent.parent.parent.parent
                        wideParent = originalParent
                        updateResponsiveParent()
                    }
                    checked: root.stagedBorderColorsFollowTheme
                    enabled: root.hypr !== null
                    onToggled: root.stagedBorderColorsFollowTheme = checked
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Border color")
                enabled: root.hypr !== null && !root.stagedBorderColorsFollowTheme
                label1.elide: Text.ElideRight
                label2.text: i18n("Follow the active theme colors by default, or configure custom colors.")
                label2.wrapMode: Text.Wrap
                template.content: Button
                {
                    property Item wideParent
                    property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)
                    function updateResponsiveParent() { if (wideParent && responsiveSectionItem) parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent }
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 8
                    text: i18n("Configure")
                    enabled: root.hypr !== null && !root.stagedBorderColorsFollowTheme
                    onClicked: borderGradientDialog.open()
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Border color direction")
                enabled: root.hypr !== null && !root.borderColorsEqual()
                label1.elide: Text.ElideRight
                label2.text: i18n("Angle of the active border color gradient in degrees.")
                label2.wrapMode: Text.Wrap
                template.content: SpinBox
                {
                    property Item wideParent
                    property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)
                    function updateResponsiveParent() { if (wideParent && responsiveSectionItem) parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent }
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 8
                    from: 0
                    to: 360
                    value: root.hypr ? root.hypr.borderGradientAngle : 45
                    enabled: root.hypr !== null && !root.borderColorsEqual()
                    onValueModified: if (root.hypr) root.hypr.borderGradientAngle = value
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Follow MauiKit radius")
                enabled: root.hypr !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Keep Hyprland window corners proportional to the MauiKit radius at 16:12.")
                label2.wrapMode: Text.Wrap
                template.content: Switch
                {
                    property Item wideParent
                    property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)
                    function updateResponsiveParent() { if (wideParent && responsiveSectionItem) parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent }
                    onResponsiveNarrowChanged: updateResponsiveParent()
                    Component.onCompleted:
                    {
                        const originalParent = parent
                        responsiveSectionItem = originalParent.parent.parent.parent
                        wideParent = originalParent
                        updateResponsiveParent()
                    }
                    checked: root.stagedRoundingFollowsMauiKit
                    enabled: root.hypr !== null
                    onToggled:
                    {
                        root.stagedRoundingFollowsMauiKit = checked
                        if (checked)
                            root.stagedWindowRounding = root.windowRoundingForBorderRadius(root.stagedBorderRadius)
                    }
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Corner radius")
                visible: !root.stagedRoundingFollowsMauiKit
                enabled: root.hypr !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Round window corners by this many pixels.")
                label2.wrapMode: Text.Wrap
                template.content: SpinBox
                {
                    property Item wideParent
                    property Item responsiveSectionItem
                    readonly property bool responsiveNarrow: responsiveSectionItem && (Maui.Handy.isMobile || responsiveSectionItem.width < Maui.Style.units.gridUnit * 30)
                    function updateResponsiveParent() { if (wideParent && responsiveSectionItem) parent = responsiveNarrow ? responsiveSectionItem.contentItem : wideParent }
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 8
                    from: 0
                    to: 128
                    value: root.stagedWindowRounding
                    enabled: root.hypr !== null
                    onValueModified: root.stagedWindowRounding = value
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
        implicitHeight: _kdeLayout.implicitHeight + Maui.Style.contentMargins * 2

        ColumnLayout
        {
            id: _kdeLayout
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            spacing: Maui.Style.space.small

            Maui.SectionHeader
            {
                Layout.fillWidth: true
                text1: i18n("Desktop Integration")
                text2: i18n("These values affect KDE, MauiKit, and other apps.")
                label2.wrapMode: Text.Wrap
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Widget style")
                enabled: kde !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Qt Widgets style used by KDE and other Qt applications.")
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18 + _widgetStyleDelete.implicitWidth + spacing
                    spacing: Maui.Style.space.small

                    ComboBox
                    {
                        popupScrollBar: true
                        id: _widgetStyleCombo
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.maximumWidth: parent.responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 13
                        Layout.preferredWidth: Maui.Style.units.gridUnit * 13
                        model: kde ? kde.widgetStyles : []
                        currentIndex: kde ? indexForString(kde.widgetStyleIds, stagedWidgetStyle) : -1
                        enabled: kde !== null
                        onActivated: root.stagedWidgetStyle = kde.widgetStyleIds[currentIndex]
                    }

                    ToolSeparator {
                        Layout.alignment: Qt.AlignVCenter
                        topPadding: root.Window.window?.toolbarSeparatorPadding ?? Maui.Style.defaultPadding
                        bottomPadding: topPadding
                    }

                    ToolButton
                    {
                        enabled: kde !== null && _widgetStyleCombo.currentIndex >= 0
                        icon.name: "view-preview"
                        onClicked:
                        {
                            _widgetStylePreviewDialog.previewName = _widgetStyleCombo.currentText
                            _widgetStylePreviewDialog.preview = kde.widgetStylePreview(kde.widgetStyleIds[_widgetStyleCombo.currentIndex])
                            _widgetStylePreviewDialog.open()
                        }
                    }

                    ToolButton {
                        id: _widgetStyleDelete
                        icon.name: "edit-delete"
                        display: ToolButton.IconOnly
                        text: i18n("Delete")
                        enabled: false
                    }
                }
            }

            Maui.FlexSectionItem {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Add icon theme")
                label2.text: i18n("Move a theme folder or install a theme from an archive.")
                label2.wrapMode: Text.WordWrap
                Button {
                    text: i18n("Choose")
                    enabled: !!root.kde && !themeChooser.installing
                    onClicked: themeChooser.choose("icon")
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Icon theme")
                enabled: kde !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Preferred desktop icon theme.")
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18 + _iconThemeDelete.implicitWidth + spacing
                    spacing: Maui.Style.space.small

                    ComboBox
                    {
                        popupScrollBar: true
                        id: _iconThemeCombo
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.maximumWidth: parent.responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 13
                        Layout.preferredWidth: Maui.Style.units.gridUnit * 13
                        model: kde ? kde.iconThemes : []
                        currentIndex: kde ? indexForString(kde.iconThemeIds, stagedIconTheme) : -1
                        enabled: kde !== null
                        onActivated:
                        {
                            root.stagedIconTheme = kde.iconThemeIds[currentIndex]
                        }
                    }

                    ToolSeparator {
                        Layout.alignment: Qt.AlignVCenter
                        topPadding: root.Window.window?.toolbarSeparatorPadding ?? Maui.Style.defaultPadding
                        bottomPadding: topPadding
                    }

                    ToolButton
                    {
                        enabled: kde !== null && _iconThemeCombo.currentIndex >= 0
                        icon.name: "view-preview"
                        onClicked:
                        {
                            _iconThemePreviewDialog.previewTheme = kde.iconThemeIds[_iconThemeCombo.currentIndex]
                            _iconThemePreviewDialog.previewName = _iconThemeCombo.currentText
                            _iconThemePreviewDialog.previewIcons = kde.iconThemePreviewIcons(_iconThemePreviewDialog.previewTheme)
                            _iconThemePreviewDialog.open()
                        }
                    }

                    ToolButton {
                        id: _iconThemeDelete
                        icon.name: "edit-delete"
                        display: ToolButton.IconOnly
                        text: i18n("Delete")
                        readonly property string themeKey: kde && _iconThemeCombo.currentIndex >= 0
                            ? "icon:" + kde.iconThemeIds[_iconThemeCombo.currentIndex] : ""
                        enabled: _iconThemeCombo.enabled && kde && kde.userThemes.indexOf(themeKey) >= 0
                        onClicked: root.deleteTheme(kde, themeKey, _iconThemeCombo.currentText)
                    }
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                enabled: kde !== null
                label1.text: i18n("Show icons in menus")
                label1.elide: Text.ElideRight
                label2.text: i18n("Display icons beside actions in application menus.")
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
                    checked: root.stagedShowIconsInMenus
                    onToggled: root.stagedShowIconsInMenus = checked
                }
            }

            Maui.FlexSectionItem {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Add color scheme")
                label2.text: i18n("Install a KDE color scheme from a .colors file.")
                label2.wrapMode: Text.WordWrap
                enabled: kde !== null && !stagedAdaptiveColorSchemeEnabled
                Button {
                    text: i18n("Choose")
                    enabled: !!root.kde && !themeChooser.installing
                    onClicked: themeChooser.choose("color")
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Color scheme")
                enabled: kde !== null && !stagedAdaptiveColorSchemeEnabled
                label1.elide: Text.ElideRight
                label2.text: i18n("Current KDE-spec color scheme.")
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18 + _colorSchemeDelete.implicitWidth + spacing
                    spacing: Maui.Style.space.small

                    ComboBox
                    {
                        popupScrollBar: true
                        id: _colorSchemeCombo
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.maximumWidth: parent.responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 13
                        Layout.preferredWidth: Maui.Style.units.gridUnit * 13
                        model: root.colorSchemeModel()
                        currentIndex: kde ? indexForString(root.colorSchemeModel(), root.colorSchemeSelection()) : -1
                        enabled: kde !== null && !stagedAdaptiveColorSchemeEnabled
                        onActivated:
                        {
                            root.stagedColorScheme = currentText.trim()
                        }
                    }

                    ToolSeparator {
                        Layout.alignment: Qt.AlignVCenter
                        topPadding: root.Window.window?.toolbarSeparatorPadding ?? Maui.Style.defaultPadding
                        bottomPadding: topPadding
                    }

                    ToolButton
                    {
                        enabled: kde !== null
                        icon.name: "view-preview"
                        onClicked:
                        {
                            _colorSchemePreviewDialog.previewScheme = _colorSchemeCombo.currentText.trim()
                            _colorSchemePreviewDialog.preview = kde.colorSchemePreview(_colorSchemePreviewDialog.previewScheme)
                            _colorSchemePreviewDialog.open()
                        }
                    }

                    ToolButton {
                        id: _colorSchemeDelete
                        icon.name: "edit-delete"
                        display: ToolButton.IconOnly
                        text: i18n("Delete")
                        readonly property string themeKey: kde && _colorSchemeCombo.currentIndex >= 0
                            ? "color:" + _colorSchemeCombo.currentText : ""
                        enabled: _colorSchemeCombo.enabled && kde && kde.userThemes.indexOf(themeKey) >= 0
                        onClicked: root.deleteTheme(kde, themeKey, _colorSchemeCombo.currentText)
                    }
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                visible: stagedAdaptiveColorSchemeEnabled
                label1.text: i18n("Synchronize wallpaper colors with KDE applications")
                enabled: false
                label1.elide: Text.ElideRight
                label2.text: i18n("Automatically applies wallpaper colors to KDE applications.")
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
                    checked: true
                    enabled: false
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                visible: wallpaperColors !== null
                enabled: root.vicinaeAvailable
                label1.text: i18n("Synchronize settings with Vicinae")
                label1.elide: Text.ElideRight
                label2.text: root.vicinaeAvailable
                    ? i18n("Apply the MauiKit theme, font, and icon theme to Vicinae.")
                    : i18n("Vicinae was not found in the PATH.")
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
                    checked: root.stagedVicinaeSynchronizationEnabled
                    onToggled: root.stagedVicinaeSynchronizationEnabled = checked
                }
            }

            Maui.FlexSectionItem {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Add cursor theme")
                label2.text: i18n("Move a theme folder or install a theme from an archive.")
                label2.wrapMode: Text.WordWrap
                Button {
                    text: i18n("Choose")
                    enabled: !!root.kde && !themeChooser.installing
                    onClicked: themeChooser.choose("cursor")
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Cursor theme")
                enabled: kde !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Preferred desktop pointer theme.")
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18 + _cursorThemeDelete.implicitWidth + spacing
                    spacing: Maui.Style.space.small

                    ComboBox
                    {
                        popupScrollBar: true
                        id: _cursorThemeCombo
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.maximumWidth: parent.responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 13
                        Layout.preferredWidth: Maui.Style.units.gridUnit * 13
                        model: kde ? kde.cursorThemes : []
                        currentIndex: kde ? indexForString(kde.cursorThemeIds, stagedCursorTheme) : -1
                        enabled: kde !== null
                        onActivated: root.stagedCursorTheme = kde.cursorThemeIds[currentIndex]
                    }

                    ToolSeparator {
                        Layout.alignment: Qt.AlignVCenter
                        topPadding: root.Window.window?.toolbarSeparatorPadding ?? Maui.Style.defaultPadding
                        bottomPadding: topPadding
                    }

                    ToolButton
                    {
                        enabled: kde !== null && _cursorThemeCombo.currentIndex >= 0
                        icon.name: "view-preview"
                        onClicked:
                        {
                            _cursorThemePreviewDialog.previewTheme = kde.cursorThemeIds[_cursorThemeCombo.currentIndex]
                            _cursorThemePreviewDialog.previewName = _cursorThemeCombo.currentText
                            _cursorThemePreviewDialog.previewImages = kde.cursorThemePreviewImages(_cursorThemePreviewDialog.previewTheme)
                            _cursorThemePreviewDialog.open()
                        }
                    }

                    ToolButton {
                        id: _cursorThemeDelete
                        icon.name: "edit-delete"
                        display: ToolButton.IconOnly
                        text: i18n("Delete")
                        readonly property string themeKey: kde && _cursorThemeCombo.currentIndex >= 0
                            ? "cursor:" + kde.cursorThemeIds[_cursorThemeCombo.currentIndex] : ""
                        enabled: _cursorThemeCombo.enabled && kde && kde.userThemes.indexOf(themeKey) >= 0
                        onClicked: root.deleteTheme(kde, themeKey, _cursorThemeCombo.currentText)
                    }
                }
            }
            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Cursor size")
                enabled: kde !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Pointer size used by KDE and MauiKit applications.")
                label2.wrapMode: Text.Wrap

                template.content: SpinBox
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 7
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 7
                    from: 0
                    to: 128
                    value: stagedKdeCursorSize
                    editable: true
                    enabled: kde !== null
                    onValueModified: stagedKdeCursorSize = value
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
        implicitHeight: _fontLayout.implicitHeight + Maui.Style.contentMargins * 2

        ColumnLayout
        {
            id: _fontLayout
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            spacing: Maui.Style.space.small

            Maui.SectionHeader
            {
                Layout.fillWidth: true
                text1: i18n("Fonts")
                text2: i18n("Configure the fonts.")
                label2.wrapMode: Text.Wrap
            }

            Maui.FlexSectionItem {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Add fonts")
                label2.text: i18n("Move font files from a folder or install them from an archive.")
                label2.wrapMode: Text.WordWrap
                Button {
                    text: i18n("Choose")
                    enabled: !!root.kde && !themeChooser.installing
                    onClicked: themeChooser.choose("font")
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Default font")
                enabled: kde !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Primary UI font used by MauiKit and KDE.")
                label2.wrapMode: Text.Wrap

                template.content: Button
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18
                    text: kde ? kde.fontLabel(kdeString("defaultFont", "")) : ""
                    enabled: kde !== null
                    onClicked:
                    {
                        if (kde)
                            openFontDialog("defaultFont", kdeString("defaultFont", ""))
                    }
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Menu font")
                enabled: kde !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Font used in KDE application menus.")
                label2.wrapMode: Text.Wrap

                template.content: Button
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18
                    text: kde ? kde.fontLabel(kdeString("menuFont", "")) : ""
                    enabled: kde !== null
                    onClicked:
                    {
                        if (kde)
                            openFontDialog("menuFont", kdeString("menuFont", ""))
                    }
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Toolbar font")
                enabled: kde !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Font used in KDE application toolbars.")
                label2.wrapMode: Text.Wrap

                template.content: Button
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18
                    text: kde ? kde.fontLabel(kdeString("toolBarFont", "")) : ""
                    enabled: kde !== null
                    onClicked:
                    {
                        if (kde)
                            openFontDialog("toolBarFont", kdeString("toolBarFont", ""))
                    }
                }
            }


            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Small font")
                enabled: kde !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Font used by KDE for secondary text.")
                label2.wrapMode: Text.Wrap

                template.content: Button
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18
                    text: kde ? kde.fontLabel(kdeString("smallFont", "")) : ""
                    enabled: kde !== null
                    onClicked:
                    {
                        if (kde)
                            openFontDialog("smallFont", kdeString("smallFont", ""))
                    }
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Monospaced font")
                enabled: kde !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Font used by KDE for code and fixed-width text.")
                label2.wrapMode: Text.Wrap

                template.content: Button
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18
                    text: kde ? kde.fontLabel(kdeString("monospaceFont", "")) : ""
                    enabled: kde !== null
                    onClicked:
                    {
                        if (kde)
                            openFontDialog("monospaceFont", kdeString("monospaceFont", ""))
                    }
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Font hinting")
                enabled: kde !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Controls how glyphs are aligned to the pixel grid.")
                label2.wrapMode: Text.Wrap
                template.content: ComboBox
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 13
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 13
                    model: gtkHintingValues
                    currentIndex: indexFor(gtkHintingValues, stagedKdeFontHinting)
                    enabled: kde !== null
                    onActivated: stagedKdeFontHinting = currentText
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Font antialiasing")
                enabled: kde !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Controls how KDE and MauiKit smooth rendered text.")
                label2.wrapMode: Text.Wrap
                template.content: ComboBox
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 13
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 13
                    model: kdeAntialiasingValues
                    currentIndex: indexFor(kdeAntialiasingValues, stagedKdeFontAntialiasing)
                    enabled: kde !== null
                    onActivated: stagedKdeFontAntialiasing = currentText
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Subpixel order")
                enabled: kde !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Controls the RGB order used for subpixel rendering.")
                label2.wrapMode: Text.Wrap
                template.content: ComboBox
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 13
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 13
                    model: gtkRgbaValues
                    currentIndex: indexFor(gtkRgbaValues, stagedKdeFontRgbaOrder)
                    enabled: kde !== null
                    onActivated: stagedKdeFontRgbaOrder = currentText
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
        implicitHeight: _gtkAppearanceLayout.implicitHeight + Maui.Style.contentMargins * 2

        ColumnLayout
        {
            id: _gtkAppearanceLayout
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            spacing: Maui.Style.space.small

            Maui.SectionHeader
            {
                Layout.fillWidth: true
                text1: i18n("GTK Appearance")
                text2: i18n("Configure GTK themes, icons, cursors, fonts, and theme preferences.")
                label2.wrapMode: Text.Wrap
            }

            Maui.FlexSectionItem {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Add GTK theme")
                label2.text: i18n("Move a theme folder or install a theme from an archive.")
                label2.wrapMode: Text.WordWrap
                Button {
                    text: i18n("Choose")
                    enabled: !!root.kde && !themeChooser.installing
                    onClicked: themeChooser.choose("gtk")
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("GTK theme")
                enabled: gtk !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Theme used by GTK applications.")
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 16 + _gtkThemeDelete.implicitWidth + spacing
                    spacing: Maui.Style.space.small

                    ComboBox
                    {
                        popupScrollBar: true
                        id: _gtkThemeCombo
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.maximumWidth: parent.responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 13
                        Layout.preferredWidth: Maui.Style.units.gridUnit * 13
                        model: gtk ? gtk.themes : []
                        currentIndex: gtk ? indexFor(gtk.themeIds, stagedGtkTheme) : -1
                        enabled: gtk !== null
                        onActivated: root.stagedGtkTheme = gtk.themeIds[currentIndex]
                    }

                    ToolSeparator {
                        Layout.alignment: Qt.AlignVCenter
                        topPadding: root.Window.window?.toolbarSeparatorPadding ?? Maui.Style.defaultPadding
                        bottomPadding: topPadding
                    }

                    ToolButton
                    {
                        enabled: gtk !== null && _gtkThemeCombo.currentIndex >= 0
                        icon.name: "view-preview"
                        onClicked:
                        {
                            const previews = gtk.gtkThemePreviews(gtk.themeIds[_gtkThemeCombo.currentIndex])
                            _gtkThemePreviewDialog.previewName = _gtkThemeCombo.currentText
                            _gtkThemePreviewDialog.previews = previews
                            _gtkThemePreviewDialog.previewStatus = previews.length > 0
                                ? i18n("Representative GTK widgets rendered with the selected theme.")
                                : i18n("No GTK preview could be rendered. Build the GTK preview helper and ensure the selected toolkit is installed.")
                            _gtkThemePreviewDialog.open()
                        }
                    }

                    ToolButton {
                        id: _gtkThemeDelete
                        icon.name: "edit-delete"
                        display: ToolButton.IconOnly
                        text: i18n("Delete")
                        readonly property string themeKey: gtk && _gtkThemeCombo.currentIndex >= 0
                            ? "gtk:" + gtk.themeIds[_gtkThemeCombo.currentIndex] : ""
                        enabled: _gtkThemeCombo.enabled && gtk && gtk.userThemes.indexOf(themeKey) >= 0
                        onClicked: root.deleteTheme(gtk, themeKey, _gtkThemeCombo.currentText)
                    }
                }
            }
            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Icon theme")
                enabled: gtk !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Icons used by GTK applications.")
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 16 + _gtkIconThemeDelete.implicitWidth + spacing
                    spacing: Maui.Style.space.small

                    ComboBox
                    {
                        popupScrollBar: true
                        id: _gtkIconThemeCombo
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.maximumWidth: parent.responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 13
                        Layout.preferredWidth: Maui.Style.units.gridUnit * 13
                        model: gtk ? gtk.iconThemes : []
                        currentIndex: gtk ? indexFor(gtk.iconThemeIds, stagedGtkIconTheme) : -1
                        enabled: gtk !== null
                        onActivated: root.stagedGtkIconTheme = gtk.iconThemeIds[currentIndex]
                    }

                    ToolSeparator {
                        Layout.alignment: Qt.AlignVCenter
                        topPadding: root.Window.window?.toolbarSeparatorPadding ?? Maui.Style.defaultPadding
                        bottomPadding: topPadding
                    }

                    ToolButton
                    {
                        enabled: gtk !== null && kde !== null && _gtkIconThemeCombo.currentIndex >= 0
                        icon.name: "view-preview"
                        onClicked:
                        {
                            _iconThemePreviewDialog.previewTheme = gtk.iconThemeIds[_gtkIconThemeCombo.currentIndex]
                            _iconThemePreviewDialog.previewName = _gtkIconThemeCombo.currentText
                            _iconThemePreviewDialog.previewIcons = kde.iconThemePreviewIcons(_iconThemePreviewDialog.previewTheme)
                            _iconThemePreviewDialog.open()
                        }
                    }

                    ToolButton {
                        id: _gtkIconThemeDelete
                        icon.name: "edit-delete"
                        display: ToolButton.IconOnly
                        text: i18n("Delete")
                        readonly property string themeKey: gtk && _gtkIconThemeCombo.currentIndex >= 0
                            ? "icon:" + gtk.iconThemeIds[_gtkIconThemeCombo.currentIndex] : ""
                        enabled: _gtkIconThemeCombo.enabled && gtk && gtk.userThemes.indexOf(themeKey) >= 0
                        onClicked: root.deleteTheme(gtk, themeKey, _gtkIconThemeCombo.currentText)
                    }
                }
            }
            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Cursor theme")
                enabled: gtk !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Pointer theme used by GTK applications.")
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 16 + _gtkCursorThemeDelete.implicitWidth + spacing
                    spacing: Maui.Style.space.small

                    ComboBox
                    {
                        popupScrollBar: true
                        id: _gtkCursorThemeCombo
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.maximumWidth: parent.responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 13
                        Layout.preferredWidth: Maui.Style.units.gridUnit * 13
                        model: gtk ? gtk.cursorThemes : []
                        currentIndex: gtk ? indexFor(gtk.cursorThemeIds, stagedGtkCursorTheme) : -1
                        enabled: gtk !== null
                        onActivated: root.stagedGtkCursorTheme = gtk.cursorThemeIds[currentIndex]
                    }

                    ToolSeparator {
                        Layout.alignment: Qt.AlignVCenter
                        topPadding: root.Window.window?.toolbarSeparatorPadding ?? Maui.Style.defaultPadding
                        bottomPadding: topPadding
                    }

                    ToolButton
                    {
                        enabled: gtk !== null && kde !== null && _gtkCursorThemeCombo.currentIndex >= 0
                        icon.name: "view-preview"
                        onClicked:
                        {
                            _cursorThemePreviewDialog.previewTheme = gtk.cursorThemeIds[_gtkCursorThemeCombo.currentIndex]
                            _cursorThemePreviewDialog.previewName = _gtkCursorThemeCombo.currentText
                            _cursorThemePreviewDialog.previewImages = kde.cursorThemePreviewImages(_cursorThemePreviewDialog.previewTheme)
                            _cursorThemePreviewDialog.open()
                        }
                    }

                    ToolButton {
                        id: _gtkCursorThemeDelete
                        icon.name: "edit-delete"
                        display: ToolButton.IconOnly
                        text: i18n("Delete")
                        readonly property string themeKey: gtk && _gtkCursorThemeCombo.currentIndex >= 0
                            ? "cursor:" + gtk.cursorThemeIds[_gtkCursorThemeCombo.currentIndex] : ""
                        enabled: _gtkCursorThemeCombo.enabled && gtk && gtk.userThemes.indexOf(themeKey) >= 0
                        onClicked: root.deleteTheme(gtk, themeKey, _gtkCursorThemeCombo.currentText)
                    }
                }
            }
            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Cursor size")
                enabled: gtk !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Pointer size used by GTK applications.")
                label2.wrapMode: Text.Wrap

                template.content: SpinBox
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 7
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 7
                    from: 0
                    to: 128
                    value: stagedGtkCursorSize
                    editable: true
                    enabled: gtk !== null
                    onValueModified: stagedGtkCursorSize = value
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Font")
                enabled: gtk !== null && kde !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Font used by GTK applications, for example Noto Sans 10.")
                label2.wrapMode: Text.Wrap

                template.content: Button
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 18
                    text: kde ? kde.fontLabel(stagedGtkFont) : stagedGtkFont
                    enabled: gtk !== null && kde !== null
                    onClicked: openFontDialog("gtkFont", stagedGtkFont)
                }
            }
            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Theme preference")
                enabled: gtk !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Choose whether GTK applications prefer the default, dark, or light theme.")
                label2.wrapMode: Text.Wrap

                template.content: ComboBox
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 13
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 13
                    model: gtkColorSchemes
                    currentIndex: indexFor(gtkColorSchemeValues, stagedGtkColorScheme)
                    enabled: gtk !== null
                    onActivated: stagedGtkColorScheme = gtkColorSchemeValues[currentIndex]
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
        implicitHeight: _gtkDetailsLayout.implicitHeight + Maui.Style.contentMargins * 2

        ColumnLayout
        {
            id: _gtkDetailsLayout
            anchors.fill: parent
            anchors.margins: Maui.Style.contentMargins
            spacing: Maui.Style.space.small

            Maui.SectionHeader
            {
                Layout.fillWidth: true
                text1: i18n("GTK Details")
                text2: i18n("Configure GTK font rendering, scaling, and sound behavior.")
                label2.wrapMode: Text.Wrap
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Font hinting")
                enabled: gtk !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Controls how glyphs are aligned to the pixel grid.")
                label2.wrapMode: Text.Wrap

                template.content: ComboBox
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 13
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 13
                    model: gtkHintingValues
                    currentIndex: indexFor(gtkHintingValues, stagedGtkFontHinting)
                    enabled: gtk !== null
                    onActivated: stagedGtkFontHinting = currentText
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Font antialiasing")
                enabled: gtk !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Controls how GTK smooths rendered text.")
                label2.wrapMode: Text.Wrap

                template.content: ComboBox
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 13
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 13
                    model: gtkAntialiasingValues
                    currentIndex: indexFor(gtkAntialiasingValues, stagedGtkFontAntialiasing)
                    enabled: gtk !== null
                    onActivated: stagedGtkFontAntialiasing = currentText
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Subpixel order")
                enabled: gtk !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Controls the RGB order used for subpixel rendering.")
                label2.wrapMode: Text.Wrap

                template.content: ComboBox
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 13
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 13
                    model: gtkRgbaValues
                    currentIndex: indexFor(gtkRgbaValues, stagedGtkFontRgbaOrder)
                    enabled: gtk !== null
                    onActivated: stagedGtkFontRgbaOrder = currentText
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Text scaling")
                enabled: gtk !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Scale GTK text from 50% to 300%.")
                label2.wrapMode: Text.Wrap

                template.content: SpinBox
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
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : Maui.Style.units.gridUnit * 8
                    Layout.preferredWidth: Maui.Style.units.gridUnit * 8
                    from: 50
                    to: 300
                    value: Math.round(stagedGtkTextScalingFactor * 100)
                    editable: true
                    enabled: gtk !== null
                    onValueModified: stagedGtkTextScalingFactor = value / 100.0
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Event sounds")
                enabled: gtk !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Enable sounds for GTK interface events.")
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
                    Layout.minimumWidth: responsiveNarrow ? 0 : -1
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : implicitWidth
                    Layout.preferredWidth: implicitWidth
                    Layout.alignment: Qt.AlignRight
                    checked: stagedGtkEventSounds
                    enabled: gtk !== null
                    onToggled: stagedGtkEventSounds = checked
                }
            }

            Maui.SectionItem
            {
                Layout.fillWidth: true
                flat: true
                label1.text: i18n("Input feedback sounds")
                enabled: gtk !== null
                label1.elide: Text.ElideRight
                label2.text: i18n("Enable sounds for input feedback.")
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
                    Layout.minimumWidth: responsiveNarrow ? 0 : -1
                    Layout.maximumWidth: responsiveNarrow ? Number.POSITIVE_INFINITY : implicitWidth
                    Layout.preferredWidth: implicitWidth
                    Layout.alignment: Qt.AlignRight
                    checked: stagedGtkInputFeedbackSounds
                    enabled: gtk !== null
                    onToggled: stagedGtkInputFeedbackSounds = checked
                }
            }
        }
    }
    FB.FileListingDialog
    {
        id: _gtkThemePreviewDialog
        maxWidth: Maui.Style.units.gridUnit * 40
        title: i18n("GTK Theme Preview")
        persistent: true

        template.visible: true
        template.iconVisible: false
        property string previewName
        property string previewStatus: i18n("Representative GTK widgets rendered with the selected theme.")
        property var previews: []

        ColumnLayout
        {
            Layout.fillWidth: true
            spacing: Maui.Style.space.medium

            Maui.SectionHeader
            {
                Layout.fillWidth: true
                text1: _gtkThemePreviewDialog.previewName
                text2: _gtkThemePreviewDialog.previewStatus
            }

            Repeater
            {
                model: _gtkThemePreviewDialog.previews

                delegate: ColumnLayout
                {
                    Layout.fillWidth: true
                    spacing: Maui.Style.space.small

                    Maui.SectionHeader
                    {
                        Layout.fillWidth: true
                        text1: modelData.toolkit
                        text2: i18n("Rendered with the selected GTK theme.")
                    }

                    Maui.Icon
                    {
                        readonly property int previewWidth: modelData.width || 460
                        readonly property int previewHeight: modelData.height || 190
                        Layout.alignment: Qt.AlignHCenter
                        Layout.minimumWidth: previewWidth
                        Layout.preferredWidth: previewWidth
                        Layout.maximumWidth: previewWidth
                        Layout.minimumHeight: previewHeight
                        Layout.preferredHeight: previewHeight
                        Layout.maximumHeight: previewHeight
                        source: modelData.image
                        smooth: true
                    }
                }
            }
        }
    }

    FB.FileListingDialog
    {
        id: _widgetStylePreviewDialog
        maxWidth: Maui.Style.units.gridUnit * 40
        title: i18n("Widget Style Preview")
        persistent: true

        template.visible: true
        template.iconVisible: false
        property string previewName
        property var preview: ({})

        ColumnLayout
        {
            Layout.fillWidth: true
            spacing: Maui.Style.space.medium

            Maui.SectionHeader
            {
                Layout.fillWidth: true
                text1: _widgetStylePreviewDialog.previewName
                text2: i18n("A sample of Qt Widgets rendered with the selected style.")
            }

            Maui.Icon
            {
                readonly property int previewWidth: _widgetStylePreviewDialog.preview.width || 460
                readonly property int previewHeight: _widgetStylePreviewDialog.preview.height || 190
                Layout.alignment: Qt.AlignHCenter
                Layout.minimumWidth: previewWidth
                Layout.preferredWidth: previewWidth
                Layout.maximumWidth: previewWidth
                Layout.minimumHeight: previewHeight
                Layout.preferredHeight: previewHeight
                Layout.maximumHeight: previewHeight
                source: _widgetStylePreviewDialog.preview.image
                smooth: true
            }
        }
    }

    FB.FileListingDialog
    {
        id: _cursorThemePreviewDialog
        maxWidth: Maui.Style.units.gridUnit * 30
        title: i18n("Cursor Theme Preview")
        persistent: true

        template.visible: true
        template.iconVisible: false
        property string previewTheme
        property string previewName
        property var previewImages: []

        ColumnLayout
        {
            Layout.fillWidth: true
            spacing: Maui.Style.space.medium

            Maui.SectionHeader
            {
                Layout.fillWidth: true
                text1: _cursorThemePreviewDialog.previewName
                text2: i18n("A sample of pointers rendered from the selected theme.")
            }

            GridLayout
            {
                Layout.alignment: Qt.AlignHCenter
                columns: 3
                columnSpacing: Maui.Style.space.big
                rowSpacing: Maui.Style.space.big

                Repeater
                {
                    model: _cursorThemePreviewDialog.previewImages

                    Maui.IconItem
                    {
                        Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                        iconSource: modelData.image
                        iconSizeHint: Math.max(modelData.width, modelData.height)
                        smooth: false
                    }
                }
            }
        }
    }

    FB.FileListingDialog
    {
        id: _iconThemePreviewDialog
        maxWidth: Maui.Style.units.gridUnit * 30
        title: i18n("Icon Theme Preview")
        persistent: true

        template.visible: true
        template.iconVisible: false
        property string previewTheme
        property string previewName
        property var previewIcons: []

        ColumnLayout
        {
            Layout.fillWidth: true
            spacing: Maui.Style.space.medium

            Maui.SectionHeader
            {
                Layout.fillWidth: true
                text1: _iconThemePreviewDialog.previewName
                text2: i18n("A small sample of icons rendered from the selected theme.")
            }

            GridLayout
            {
                Layout.alignment: Qt.AlignHCenter
                columns: 4
                columnSpacing: Maui.Style.space.small
                rowSpacing: Maui.Style.space.small

                Repeater
                {
                    model: _iconThemePreviewDialog.previewIcons

                    Maui.IconItem
                    {
                        Layout.alignment: Qt.AlignHCenter
                        iconSource: modelData.icon
                        iconSizeHint: modelData.size
                        smooth: false
                    }
                }
            }
        }
    }

    FB.FileListingDialog
    {
        id: _colorSchemePreviewDialog
        maxWidth: Maui.Style.units.gridUnit * 30
        title: i18n("Color Scheme Preview")
        persistent: true

        template.visible: true
        template.iconVisible: false
        property string previewScheme
        property var preview: ({})

        function schemeColor(role, fallback)
        {
            return preview && preview[role] ? preview[role] : fallback
        }

        ColumnLayout
        {
            Layout.fillWidth: true
            spacing: Maui.Style.space.medium

            Maui.SectionHeader
            {
                Layout.fillWidth: true
                text1: _colorSchemePreviewDialog.previewScheme
                text2: i18n("A palette and interface sample using the selected scheme.")
            }

            Maui.ColorsRow
            {
                Layout.fillWidth: true
                colors: _colorSchemePreviewDialog.preview.colors || []
            }

            Rectangle
            {
                Layout.fillWidth: true
                Layout.preferredWidth: Maui.Style.units.gridUnit * 20
                implicitHeight: _previewWindowLayout.implicitHeight + Maui.Style.contentMargins * 2
                radius: Maui.Style.radiusV
                color: _colorSchemePreviewDialog.schemeColor("windowBackground", Maui.Theme.backgroundColor)
                border.color: _colorSchemePreviewDialog.schemeColor("focusColor", Maui.Theme.highlightColor)
                border.width: 3
                clip: true

                ColumnLayout
                {
                    id: _previewWindowLayout
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Maui.Style.contentMargins
                    spacing: Maui.Style.space.small

                    Label
                    {
                        Layout.alignment: Qt.AlignHCenter
                        text: i18n("Window title")
                        color: _colorSchemePreviewDialog.schemeColor("windowForeground", Maui.Theme.textColor)
                    }

                    RowLayout
                    {
                        Layout.fillWidth: true
                        spacing: Maui.Style.space.small

                        Label
                        {
                            Layout.fillWidth: true
                            text: i18n("Window text")
                            color: _colorSchemePreviewDialog.schemeColor("windowForeground", Maui.Theme.textColor)
                        }

                        Button
                        {
                            Layout.preferredWidth: Maui.Style.units.gridUnit * 6
                            text: i18n("Button")
                            Maui.Theme.backgroundColor: _colorSchemePreviewDialog.schemeColor("buttonBackground", "#3a3a4d")
                            Maui.Theme.textColor: _colorSchemePreviewDialog.schemeColor("buttonForeground", "#f2f2f7")
                            Maui.Theme.highlightColor: _colorSchemePreviewDialog.schemeColor("focusColor", "#26c6da")
                            Maui.Theme.highlightedTextColor: _colorSchemePreviewDialog.schemeColor("selectionForeground", "#ffffff")
                        }
                    }

                    Rectangle
                    {
                        Layout.fillWidth: true
                        implicitHeight: _previewViewLayout.implicitHeight + Maui.Style.contentMargins * 2
                        radius: Maui.Style.radiusV / 2
                        color: _colorSchemePreviewDialog.schemeColor("viewBackground", Maui.Theme.alternateBackgroundColor)

                        ColumnLayout
                        {
                            id: _previewViewLayout
                            anchors.fill: parent
                            anchors.margins: Maui.Style.contentMargins
                            spacing: Maui.Style.space.small

                            RowLayout
                            {
                                Layout.fillWidth: true
                                spacing: Maui.Style.space.small

                                Label
                                {
                                    text: i18n("Normal text")
                                    color: _colorSchemePreviewDialog.schemeColor("viewForeground", Maui.Theme.textColor)
                                }

                                Label
                                {
                                    text: i18n("Link")
                                    color: _colorSchemePreviewDialog.schemeColor("linkForeground", Maui.Theme.linkColor)
                                    font.underline: true
                                }

                                Label
                                {
                                    text: i18n("Visited")
                                    color: _colorSchemePreviewDialog.schemeColor("visitedForeground", Maui.Theme.linkColor)
                                    font.underline: true
                                }
                            }

                            Rectangle
                            {
                                Layout.fillWidth: true
                                implicitHeight: _selectedTextRow.implicitHeight + Maui.Style.space.small
                                radius: Maui.Style.radiusV / 2
                                color: _colorSchemePreviewDialog.schemeColor("selectionBackground", Maui.Theme.highlightColor)

                                RowLayout
                                {
                                    id: _selectedTextRow
                                    anchors.fill: parent
                                    anchors.leftMargin: Maui.Style.space.small
                                    anchors.rightMargin: Maui.Style.space.small
                                    spacing: Maui.Style.space.small

                                    Label
                                    {
                                        text: i18n("Selected text")
                                        color: _colorSchemePreviewDialog.schemeColor("selectionForeground", Maui.Theme.highlightedTextColor)
                                    }

                                    Label
                                    {
                                        text: i18n("Link")
                                        color: _colorSchemePreviewDialog.schemeColor("selectionLinkForeground", Maui.Theme.highlightedTextColor)
                                        font.underline: true
                                    }

                                    Label
                                    {
                                        text: i18n("Visited")
                                        color: _colorSchemePreviewDialog.schemeColor("selectionVisitedForeground", Maui.Theme.highlightedTextColor)
                                        font.underline: true
                                    }
                                }
                            }

                            RowLayout
                            {
                                Layout.fillWidth: true
                                spacing: Maui.Style.space.small

                                Label
                                {
                                    text: i18n("Disabled text")
                                    color: _colorSchemePreviewDialog.schemeColor("inactiveForeground", Maui.Theme.disabledTextColor)
                                }

                                Label
                                {
                                    text: i18n("Link")
                                    color: _colorSchemePreviewDialog.schemeColor("inactiveForeground", Maui.Theme.disabledTextColor)
                                    font.underline: true
                                }

                                Item
                                {
                                    Layout.fillWidth: true
                                }

                                ToolButton
                                {
                                    icon.name: "document-open"
                                    display: ToolButton.IconOnly
                                    flat: false
                                    Maui.Theme.backgroundColor: _colorSchemePreviewDialog.schemeColor("buttonBackground", "#3a3a4d")
                                    Maui.Theme.textColor: _colorSchemePreviewDialog.schemeColor("buttonForeground", "#f2f2f7")
                                    Maui.Theme.highlightColor: _colorSchemePreviewDialog.schemeColor("focusColor", "#26c6da")
                                    Maui.Theme.highlightedTextColor: _colorSchemePreviewDialog.schemeColor("selectionForeground", "#ffffff")
                                }

                                ToolButton
                                {
                                    enabled: false
                                    icon.name: "edit-delete"
                                    display: ToolButton.IconOnly
                                    flat: false
                                    Maui.Theme.backgroundColor: _colorSchemePreviewDialog.schemeColor("buttonBackground", "#3a3a4d")
                                    Maui.Theme.textColor: _colorSchemePreviewDialog.schemeColor("inactiveForeground", "#888899")
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Loader
    {
        id: _fontPickerDialogLoader
        active: false
        onLoaded: item.open()
        sourceComponent: Component
        {
            Maui.InfoDialog
            {
                id: _fontSettingsDialog
                padding: 0
                spacing: Maui.Style.space.small
                Binding {
                    target: _fontSettingsDialog.contentItem
                    property: "rightPadding"
                    value: Maui.Style.contentMargins + _fontSettingsDialog.contentItem.effectiveScrollBarWidth
                }
                Binding {
                    target: _fontSettingsDialog.footer
                    property: "padding"
                    value: Maui.Style.contentMargins
                }
                width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
                height: parent ? Math.min(implicitHeight, parent.height - topMargin - bottomMargin) : implicitHeight
                property alias mfont: _settingsFontPicker.mfont
                property alias showStyle: _settingsFontPicker.showStyle
                readonly property alias model: _settingsFontPicker.model
                implicitWidth: Maui.Style.units.gridUnit * 22
                title: i18n("Fonts")
                Maui.FontPicker
                {
                    id: _settingsFontPicker
                    showStyle: false
                    Layout.fillWidth: true
                    Component.onCompleted: {
                        for (const row of contentItem.children) {
                            if (row instanceof Maui.FlexSectionItem || row instanceof Maui.SectionItem) {
                                row.leftPadding = 0
                                row.rightPadding = 0
                                for (const field of row.content) {
                                    if (field instanceof ComboBox)
                                        field.popupScrollBar = true
                                }
                            }
                        }
                    }
                }
                Binding
                {
                    target: _settingsFontPicker.model
                    property: "onlyMonospaced"
                    value: root.fontDialogSettingName === "monospaceFont"
                    when: !!_settingsFontPicker.model
                }
                standardButtons: Dialog.Cancel | Dialog.Apply
                property Action dialogCancelAction: Action { text: i18n("Cancel"); onTriggered: _fontSettingsDialog.close() }
                property Action dialogApplyAction: Action { text: i18n("Accept"); onTriggered: _fontSettingsDialog.accept() }
                mfont: root.fontDialogFont

                onAccepted:
                {
                    if (root.kde && root.fontDialogSettingName.length > 0)
                        root.setStagedFont(root.fontDialogSettingName, mfont)

                    close()
                }
                Component.onCompleted: {
                    standardButton(Dialog.Cancel).action = _fontSettingsDialog.dialogCancelAction
                    standardButton(Dialog.Cancel).text = Qt.binding(() => _fontSettingsDialog.dialogCancelAction.text)
                    standardButton(Dialog.Cancel).enabled = Qt.binding(() => _fontSettingsDialog.dialogCancelAction.enabled)
                    standardButton(Dialog.Apply).action = _fontSettingsDialog.dialogApplyAction
                    standardButton(Dialog.Apply).text = Qt.binding(() => _fontSettingsDialog.dialogApplyAction.text)
                    standardButton(Dialog.Apply).enabled = Qt.binding(() => _fontSettingsDialog.dialogApplyAction.enabled)
                }
            }
        }
    }


    Maui.InfoDialog
    {
        id: borderGradientDialog
        padding: 0
        spacing: Maui.Style.space.small
        Binding {
            target: borderGradientDialog.contentItem
            property: "rightPadding"
            value: Maui.Style.contentMargins + borderGradientDialog.contentItem.effectiveScrollBarWidth
        }
        Binding {
            target: borderGradientDialog.footer
            property: "padding"
            value: Maui.Style.contentMargins
        }
        width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
        height: parent ? Math.min(implicitHeight, parent.height - topMargin - bottomMargin) : implicitHeight
        implicitWidth: Maui.Style.units.gridUnit * 30
        title: i18n("Border Color Gradient")
        property string pendingStartColor: root.rgbaToHex(root.borderStartColor(), "#26c6da")
        property string pendingEndColor: root.rgbaToHex(root.borderEndColor(), "#2eefff")
        property string pendingInactiveColor: root.rgbaToHex(root.inactiveBorderColor(), "#595959")

        onOpened:
        {
            pendingStartColor = root.rgbaToHex(root.borderStartColor(), "#26c6da")
            pendingEndColor = root.rgbaToHex(root.borderEndColor(), "#2eefff")
            pendingInactiveColor = root.rgbaToHex(root.inactiveBorderColor(), "#595959")
            _startColorField.text = pendingStartColor
            _endColorField.text = pendingEndColor
            _inactiveColorField.text = pendingInactiveColor
        }

        function applyPendingColors()
        {
            if (root.hypr)
            {
                root.hypr.activeBorderColorStart = root.hexToRgba(pendingStartColor, root.borderStartColor())
                root.hypr.activeBorderColorEnd = root.hexToRgba(pendingEndColor, root.borderEndColor())
                root.hypr.inactiveBorderColor = root.hexToRgba(pendingInactiveColor, root.inactiveBorderColor())
                root.stagedBorderColorsFollowTheme = false
                root.hypr.borderColorsFollowTheme = false
            }
        }

        Maui.SectionGroup
        {
            title: i18n("Start Color")
            description: i18n("Choose a preset or enter a hex color.")
            Layout.fillWidth: true

            Maui.ColorsRow
            {
                Layout.fillWidth: true
                currentColor: borderGradientDialog.pendingStartColor
                colors: ["#33ccff", "#00ff99", "#ffcc33", "#ff6699", "#ffffff", "#000000"]
                onColorPicked: (color) =>
                {
                    borderGradientDialog.pendingStartColor = String(color)
                    _startColorField.text = borderGradientDialog.pendingStartColor
                }
            }

            Maui.FlexSectionItem
            {
                leftPadding: 0
                rightPadding: 0
                label1.text: i18n("Hex")
                label2.text: i18n("Use #RRGGBB format.")
                Maui.TextField
                {
                    id: _startColorField
                    Layout.fillWidth: true
                    placeholderText: "#33ccff"
                    text: borderGradientDialog.pendingStartColor
                    onTextEdited:
                    {
                        if (/^#[0-9a-fA-F]{6}$/.test(text.trim()))
                            borderGradientDialog.pendingStartColor = text.trim()
                    }
                }
            }
        }

        Maui.SectionGroup
        {
            title: i18n("End Color")
            description: i18n("Choose a preset or enter a hex color.")
            Layout.fillWidth: true

            Maui.ColorsRow
            {
                Layout.fillWidth: true
                currentColor: borderGradientDialog.pendingEndColor
                colors: ["#33ccff", "#00ff99", "#ffcc33", "#ff6699", "#ffffff", "#000000"]
                onColorPicked: (color) =>
                {
                    borderGradientDialog.pendingEndColor = String(color)
                    _endColorField.text = borderGradientDialog.pendingEndColor
                }
            }

            Maui.FlexSectionItem
            {
                leftPadding: 0
                rightPadding: 0
                label1.text: i18n("Hex")
                label2.text: i18n("Use #RRGGBB format.")
                Maui.TextField
                {
                    id: _endColorField
                    Layout.fillWidth: true
                    placeholderText: "#00ff99"
                    text: borderGradientDialog.pendingEndColor
                    onTextEdited:
                    {
                        if (/^#[0-9a-fA-F]{6}$/.test(text.trim()))
                            borderGradientDialog.pendingEndColor = text.trim()
                    }
                }
            }
        }

        Maui.SectionGroup
        {
            title: i18n("Inactive Border Color")
            description: i18n("Choose a preset or enter a hex color.")
            Layout.fillWidth: true

            Maui.ColorsRow
            {
                Layout.fillWidth: true
                currentColor: borderGradientDialog.pendingInactiveColor
                colors: ["#595959", "#333333", "#777777", "#999999", "#ffffff", "#000000"]
                onColorPicked: (color) =>
                {
                    borderGradientDialog.pendingInactiveColor = String(color)
                    _inactiveColorField.text = borderGradientDialog.pendingInactiveColor
                }
            }

            Maui.FlexSectionItem
            {
                leftPadding: 0
                rightPadding: 0
                label1.text: i18n("Hex")
                label2.text: i18n("Use #RRGGBB format.")
                Maui.TextField
                {
                    id: _inactiveColorField
                    Layout.fillWidth: true
                    placeholderText: "#595959"
                    text: borderGradientDialog.pendingInactiveColor
                    onTextEdited:
                    {
                        if (/^#[0-9a-fA-F]{6}$/.test(text.trim()))
                            borderGradientDialog.pendingInactiveColor = text.trim()
                    }
                }
            }
        }

        standardButtons: Dialog.Cancel | Dialog.Apply
        property Action dialogCancelAction: Action
        {
            text: i18n("Cancel")
            onTriggered: borderGradientDialog.close()
        }
        property Action dialogApplyAction: Action
        {
            text: i18n("Accept")
            onTriggered:
            {
                borderGradientDialog.applyPendingColors()
                borderGradientDialog.close()
            }
        }
        Component.onCompleted: {
            standardButton(Dialog.Cancel).action = borderGradientDialog.dialogCancelAction
            standardButton(Dialog.Cancel).text = Qt.binding(() => borderGradientDialog.dialogCancelAction.text)
            standardButton(Dialog.Cancel).enabled = Qt.binding(() => borderGradientDialog.dialogCancelAction.enabled)
            standardButton(Dialog.Apply).action = borderGradientDialog.dialogApplyAction
            standardButton(Dialog.Apply).text = Qt.binding(() => borderGradientDialog.dialogApplyAction.text)
            standardButton(Dialog.Apply).enabled = Qt.binding(() => borderGradientDialog.dialogApplyAction.enabled)
        }
    }


}
