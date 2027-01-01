import QtQuick
import CoolRetroTerm 1.0

import "utils.js" as Utils

QtObject {
    id: profile

    property real windowOpacity: 1.0
    property real ambientLight: 0.2
    property real contrast: 0.8
    property real brightness: 0.5
    property bool blinkingCursor: false
    property int clipboardPolicy: 1 // QMLTermSession.Ask

    property string _backgroundColor: "#000000"
    property string _fontColor: "#ff8100"
    property string _frameColor: "#ffffff"
    property string saturatedColor: Utils.mix(Utils.strToColor(_fontColor), Utils.strToColor("#FFFFFF"), saturationColor * 0.5)
    property color fontColor: Utils.mix(Utils.strToColor(_backgroundColor), Utils.strToColor(saturatedColor), 0.7 + contrast * 0.3)
    property color backgroundColor: Utils.mix(Utils.strToColor(saturatedColor), Utils.strToColor(_backgroundColor), 0.7 + contrast * 0.3)
    property color frameColor: Utils.strToColor(_frameColor)

    property real staticNoise: 0.12
    property real screenCurvature: 0.3
    property real glowingLine: 0.2
    property real burnIn: 0.25
    property real bloom: 0.55
    property bool preserveTerminalColors: false
    property real chromaColor: 0.25
    property real saturationColor: 0.25
    property real jitter: 0.2
    property real horizontalSync: 0.08
    property real flickering: 0.1
    property real rgbShift: 0.0

    property real _frameShininess: 0.2
    property real frameShininess: _frameShininess * 0.5
    property real _frameSize: 0.2
    property real frameSize: _frameSize * 0.05
    property real _screenRadius: 0.2
    property real screenRadius: Utils.lint(4.0, 120.0, _screenRadius)
    property real _margin: 0.5
    property real margin: Utils.lint(1.0, 40.0, _margin) + (1.0 - Math.SQRT1_2) * screenRadius
    readonly property bool frameEnabled: ambientLight > 0 || _frameSize > 0 || screenCurvature > 0

    readonly property int no_rasterization: 0
    readonly property int modern_rasterization: 4
    readonly property int bundled_fonts: 0
    readonly property int system_fonts: 1

    readonly property real baseFontScaling: 0.75
    property string savedProfileId: "" // Library identity; not part of an exported profile.
    property real profileFontScale: 1.0
    property real fontZoomOffset: 0.0 // Session-local; never stored in a profile.
    property real fontScaling: 1.0
    readonly property real totalFontScaling: baseFontScaling * fontScaling
    property alias rasterization: fontManager.rasterization
    property alias fontSource: fontManager.fontSource
    property alias fontWidth: fontManager.fontWidth
    property alias lineSpacing: fontManager.lineSpacing
    readonly property alias lowResolutionFont: fontManager.lowResolutionFont
    property alias fontName: fontManager.fontName
    readonly property alias filteredFontList: fontManager.filteredFontList
    readonly property FontManager fontManager: FontManager {
        id: fontManager
        baseFontScaling: profile.baseFontScaling
        fontScaling: profile.fontScaling
    }

    // Map persisted names to editable properties; derived colors and dimensions
    // must never be assigned when reading a profile.
    readonly property var fields: ({
        backgroundColor: "_backgroundColor", fontColor: "_fontColor",
        flickering: "flickering", horizontalSync: "horizontalSync", staticNoise: "staticNoise",
        preserveTerminalColors: "preserveTerminalColors",
        chromaColor: "chromaColor", saturationColor: "saturationColor",
        screenCurvature: "screenCurvature", glowingLine: "glowingLine", burnIn: "burnIn", bloom: "bloom",
        rasterization: "rasterization", jitter: "jitter", rgbShift: "rgbShift",
        brightness: "brightness", contrast: "contrast", ambientLight: "ambientLight", windowOpacity: "windowOpacity",
        fontSource: "fontSource", fontName: "fontName", fontWidth: "fontWidth", lineSpacing: "lineSpacing",
        profileFontScale: "profileFontScale",
        margin: "_margin", blinkingCursor: "blinkingCursor", frameSize: "_frameSize",
        screenRadius: "_screenRadius", frameColor: "_frameColor", frameShininess: "_frameShininess"
    })

    function snapshot() {
        var settings = {}
        for (var key of Object.keys(fields))
            settings[key] = profile[fields[key]]
        settings.clipboardPolicy = clipboardPolicy
        return settings
    }

    function apply(settings) {
        // Old profiles and unknown values never inherit a more permissive policy.
        clipboardPolicy = settings.clipboardPolicy === 0 || settings.clipboardPolicy === 2
                ? settings.clipboardPolicy : 1
        // Presets that specify a phosphor mix but predate the color mode keep their original tint.
        if (settings.preserveTerminalColors === undefined && settings.chromaColor !== undefined)
            preserveTerminalColors = false
        // Set rasterization and font source before the name: both filter the font list.
        for (var key of Object.keys(fields)) {
            if (settings[key] !== undefined)
                profile[fields[key]] = settings[key]
        }
    }

    function applyString(profileString) {
        var settings = JSON.parse(profileString)
        if (settings.profileFontScale === undefined)
            settings.profileFontScale = 1.0
        apply(settings)
    }
}
