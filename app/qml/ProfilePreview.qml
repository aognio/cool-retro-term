// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Window

// Supply a TerminalProfile, not a terminal session. The sample never runs a command.
ShaderTerminal {
    id: preview
    implicitWidth: 320
    implicitHeight: 200

    property bool active: true
    renderingActive: active && visible && width > 0 && height > 0 &&
                     Window.window?.visible === true && Window.window.visibility !== Window.Minimized
    effectsTime: clock.time
    normalizedWindowScale: 8 / 7 // Same as a 1024 × 768 terminal window.
    frameRadiusScale: Math.min(width / 1024, height / 768)
    opacity: terminalProfile.windowOpacity * 0.3 + 0.7

    source: sampleTexture
    burnInEffect: phosphorTrail
    screenResolution: Qt.size(width * Screen.devicePixelRatio * appSettings.windowScaling,
                              height * Screen.devicePixelRatio * appSettings.windowScaling)
    // Keep the raster mask visible on small previews even on a 1× display.
    readonly property real rasterPitch: terminalProfile.rasterization > 0 &&
                                        terminalProfile.rasterization < terminalProfile.modern_rasterization ? 3 : 1
    virtualResolution: Qt.size(Math.max(1, width / rasterPitch), Math.max(1, height / rasterPitch))

    readonly property real miniatureScale: Math.min(width / implicitWidth, height / implicitHeight)
    property string sampleFont: Qt.platform.os === "osx" ? "Menlo" : "Monospace"
    property real sampleGlyphHeight: 24
    property bool cursorLit: true

    TimeManager {
        id: clock
        enableTimer: preview.renderingActive && preview.needsEffectClock
    }

    // A blinking cursor gives burn-in something to leave behind, without changing the sample text.
    Timer {
        running: preview.renderingActive && (terminalProfile.blinkingCursor || terminalProfile.burnIn > 0)
        interval: 650
        repeat: true
        onTriggered: preview.cursorLit = !preview.cursorLit
        onRunningChanged: if (!running) preview.cursorLit = true
    }

    Connections {
        target: terminalProfile.fontManager
        function onTerminalFontChanged(family, pixelSize, lineSpacing, screenScaling, fontWidth, fallback, lowResolutionFont) {
            preview.sampleFont = family
            preview.sampleGlyphHeight = pixelSize * screenScaling
        }
    }
    onTerminalProfileChanged: terminalProfile.fontManager.refresh()
    Component.onCompleted: terminalProfile.fontManager.refresh()

    Rectangle {
        id: sampleSurface
        anchors.fill: parent
        clip: true
        color: terminalProfile.preserveTerminalColors ? terminalProfile._backgroundColor : "black"

        Text {
            id: sampleText
            readonly property real gutter: 10 * preview.miniatureScale + terminalProfile.margin * preview.frameRadiusScale
            readonly property real glyphStretch: Math.max(0.1, terminalProfile.fontWidth)
            x: gutter
            y: gutter
            width: Math.max(1, (parent.width - 2 * gutter) / glyphStretch)
            height: Math.max(1, parent.height - 2 * gutter)
            transform: Scale { xScale: sampleText.glyphStretch }
            verticalAlignment: Text.AlignVCenter
            textFormat: Text.StyledText
            color: terminalProfile.preserveTerminalColors ? terminalProfile._fontColor : "white"
            font.family: preview.sampleFont
            font.pixelSize: Math.max(5, Math.round(preview.sampleGlyphHeight * 0.65 * preview.miniatureScale))
            minimumPixelSize: 5
            fontSizeMode: Text.Fit
            lineHeight: 1 + terminalProfile.lineSpacing
            lineHeightMode: Text.ProportionalHeight

            // Fixed ANSI-style swatches, sampled from the terminal's color scheme.
            text: '<font color="#18a7b5">retro@crt</font>:~$ ls<br>' +
                  '<font color="#2b6cc4">src/</font>&nbsp; README.md&nbsp; <font color="#1cac78">run.sh</font><br>' +
                  '<font color="#1cac78">OK</font>&nbsp;&nbsp; <font color="#f8d568">WARN</font>&nbsp;&nbsp; ' +
                  '<font color="#ff2b2b">ERR</font><br>ready&gt; ' + (preview.cursorLit ? '█' : '&nbsp;')
            onTextChanged: if (phosphorTrail) phosphorTrail.completelyUpdate()
        }
    }

    ShaderEffectSource {
        id: sampleTexture
        sourceItem: sampleSurface
        hideSource: true
        visible: false
        live: preview.renderingActive
        onLiveChanged: if (live) scheduleUpdate()
        wrapMode: ShaderEffectSource.Repeat
    }

    Item {
        anchors.fill: parent
        BurnInEffect {
            id: phosphorTrail
            terminalProfile: preview.terminalProfile
            inputSource: sampleTexture
            effectsTime: preview.effectsTime
            renderingActive: preview.renderingActive
        }
    }
}
