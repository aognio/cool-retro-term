/*******************************************************************************
* Copyright (c) 2013-2021 "Filippo Scognamiglio"
* https://github.com/Swordfish90/cool-retro-term
*
* This file is part of cool-retro-term.
*
* cool-retro-term is free software: you can redistribute it and/or modify
* it under the terms of the GNU General Public License as published by
* the Free Software Foundation, either version 3 of the License, or
* (at your option) any later version.
*
* This program is distributed in the hope that it will be useful,
* but WITHOUT ANY WARRANTY; without even the implied warranty of
* MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
* GNU General Public License for more details.
*
* You should have received a copy of the GNU General Public License
* along with this program.  If not, see <http://www.gnu.org/licenses/>.
*******************************************************************************/

import QtQuick 2.2
import QtQuick.Controls 2.0
import QtQuick.Layouts 1.3

import QMLTermWidget 2.0

import "menus"
import "utils.js" as Utils

Item{
    id: terminalContainer
    required property TerminalProfile terminalProfile
    required property string initialWorkingDirectory
    required property real effectsTime
    signal sessionFinished()

    property size virtualResolution: Qt.size(kterminal.totalWidth, kterminal.totalHeight)
    property alias mainTerminal: kterminal

    property ShaderEffectSource mainSource: kterminalSource
    property BurnInEffect burnInEffect: burnInEffect
    property real fontWidth: 1.0
    property real screenScaling: 1.0
    property real scaleTexture: 1.0
    property alias title: ksession.title
    property alias kterminal: kterminal
    property bool isActive: false
    property bool renderingActive: true
    property bool localSelectionMode: false

    onIsActiveChanged: if (!isActive && kterminal) kterminal.cancelMouseGesture()
    Component.onCompleted: localSelectionMode = appSettings.defaultLocalSelectionMode

    property size terminalSize: kterminal.terminalSize
    property size fontMetrics: kterminal.fontMetrics

    // Manage copy and paste
    Connections {
        target: copyAction

        onTriggered: {
            if (terminalContainer.isActive) {
                kterminal.copyClipboard()
            }
        }
    }
    Connections {
        target: pasteAction

        onTriggered: {
            if (terminalContainer.isActive) {
                kterminal.pasteClipboard()
            }
        }
    }

    //When settings are updated sources need to be redrawn.
    Connections {
        target: terminalProfile

        onFontScalingChanged: {
            terminalContainer.updateSources()
        }

        onFontWidthChanged: {
            terminalContainer.updateSources()
        }
    }
    Connections {
        target: terminalContainer

        onWidthChanged: {
            terminalContainer.updateSources()
        }

        onHeightChanged: {
            terminalContainer.updateSources()
        }
    }

    function updateSources() {
        kterminal.update()
    }

    Rectangle {
        id: terminalSurface
        width: kterminal.totalWidth
        height: kterminal.totalHeight
        color: terminalProfile.preserveTerminalColors ? terminalProfile._backgroundColor : "black"
    }

    QMLTermWidget {
        id: kterminal
        parent: terminalSurface
        x: margin
        y: margin

        property int textureResolutionScale: terminalProfile.lowResolutionFont ? Screen.devicePixelRatio : 1
        property int margin: terminalProfile.margin / screenScaling
        property int totalWidth: Math.floor(terminalContainer.width / (screenScaling * fontWidth))
        property int totalHeight: Math.floor(terminalContainer.height / screenScaling)

        property int rawWidth: totalWidth - 2 * margin
        property int rawHeight: totalHeight - 2 * margin

        textureSize: Qt.size(width / textureResolutionScale, height / textureResolutionScale)

        width: ensureMultiple(rawWidth, Screen.devicePixelRatio)
        height: ensureMultiple(rawHeight, Screen.devicePixelRatio)

        /** Ensure size is a multiple of factor. This is needed for pixel perfect scaling on highdpi screens. */
        function ensureMultiple(size, factor) {
            return Math.round(size / factor) * factor;
        }

        fullCursorHeight: true
        blinkingCursor: terminalProfile.blinkingCursor
        forceLocalSelection: terminalContainer.localSelectionMode
        localScrollbackOnly: appSettings.localScrollbackOnly
        copyOnSelect: appSettings.copyOnSelect
        visualUpdatesEnabled: terminalContainer.renderingActive
        onImagePainted: burnInEffect.completelyUpdate()

        colorScheme: "cool-retro-term"
        // The legacy shader expects white-on-black input. Native RGB instead
        // uses the theme for default colors only; ANSI entries remain separate.
        defaultForegroundColor: terminalProfile.preserveTerminalColors ? terminalProfile._fontColor : "white"
        defaultBackgroundColor: terminalSurface.color

        session: QMLTermSession {
            id: ksession
            clipboardPolicy: terminalProfile.clipboardPolicy
            osc52MaxBytes: appSettings.osc52MaxKiB * 1024

            onClipboardConsentRequested: function(primarySelection, byteCount) {
                clipboardPrompt.primarySelection = primarySelection
                clipboardPrompt.byteCount = byteCount
            }
            onFinished: {
                terminalContainer.sessionFinished()
            }
        }

        QMLTermScrollbar {
            id: kterminalScrollbar
            terminal: kterminal
            anchors.margins: width * 0.5
            width: terminal.fontMetrics.width * 0.75
            Rectangle {
                anchors.fill: parent
                anchors.topMargin: 1
                anchors.bottomMargin: 1
                color: "white"
                opacity: 0.7
            }
        }

        function handleFontChanged(fontFamily, pixelSize, lineSpacing, screenScaling, fontWidth, fallbackFontFamily, lowResolutionFont) {
            kterminal.lineSpacing = lineSpacing;
            kterminal.antialiasText = !lowResolutionFont;
            kterminal.smooth = !lowResolutionFont;
            kterminal.enableBold = !lowResolutionFont;
            kterminal.enableItalic = !lowResolutionFont;

            kterminal.font = Qt.font({
                family: fontFamily,
                pixelSize: pixelSize
            });

            terminalContainer.fontWidth = fontWidth;
            terminalContainer.screenScaling = screenScaling;
            scaleTexture = Math.max(1.0, Math.floor(screenScaling * appSettings.windowScaling));
        }

        Connections {
            target: appSettings

            onWindowScalingChanged: {
                scaleTexture = Math.max(1.0, Math.floor(terminalContainer.screenScaling * appSettings.windowScaling));
            }
        }

        function startSession() {
            // Retrieve the variable set in main.cpp if arguments are passed.
            if (defaultCmd) {
                ksession.setShellProgram(defaultCmd);
                ksession.setArgs(defaultCmdArgs);
            } else if (appSettings.useCustomCommand) {
                var args = Utils.tokenizeCommandLine(appSettings.customCommand);
                ksession.setShellProgram(args[0]);
                ksession.setArgs(args.slice(1));
            } else if (!defaultCmd && appSettings.isMacOS) {
                // OSX Requires the following default parameters for auto login.
                ksession.setArgs(["-i", "-l"]);
            }

            ksession.initialWorkingDirectory = terminalContainer.initialWorkingDirectory;

            ksession.startShellProgram();
            forceActiveFocus();
        }
        Component.onCompleted: {
            terminalProfile.fontManager.terminalFontChanged.connect(handleFontChanged);
            terminalProfile.fontManager.refresh()
            startSession();
        }
        Component.onDestruction: {
            if (terminalProfile)
                terminalProfile.fontManager.terminalFontChanged.disconnect(handleFontChanged);
        }
    }

    Component {
        id: shortContextMenu
        ShortContextMenu { }
    }

    Component {
        id: fullContextMenu
        FullContextMenu { }
    }

    Loader {
        id: menuLoader
        sourceComponent: (appSettings.isMacOS || (appSettings.showMenubar && !terminalWindow.fullscreen) ? shortContextMenu : fullContextMenu)
    }
    property alias contextmenu: menuLoader.item

    MouseArea {
        property real margin: terminalProfile.margin
        property real frameSize: terminalProfile.frameSize * terminalWindow.normalizedWindowScale

        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        hoverEnabled: true
        anchors.fill: parent
        onCanceled: kterminal.cancelMouseGesture()
        cursorShape: kterminal.terminalUsesMouse ? Qt.ArrowCursor : Qt.IBeamCursor
        onWheel: function(wheel) {
            if (wheel.modifiers & Qt.ControlModifier) {
               wheel.angleDelta.y > 0 ? zoomIn.trigger() : zoomOut.trigger();
            } else {
                var coord = correctDistortion(wheel.x, wheel.y);
                kterminal.simulateWheel(coord.x, coord.y, wheel.buttons, wheel.modifiers, wheel.angleDelta);
            }
        }
        onDoubleClicked: function(mouse) { press(mouse, true) }
        onPressed: function(mouse) { press(mouse, false) }

        function press(mouse, doubleClick) {
            kterminal.forceActiveFocus()
            if (mouse.button === Qt.RightButton && !kterminal.shouldForwardMouse(mouse.modifiers)) {
                contextmenu.popup()
                return
            }
            var coord = correctDistortion(mouse.x, mouse.y)
            if (doubleClick && mouse.button === Qt.LeftButton)
                kterminal.simulateMouseDoubleClick(coord.x, coord.y, mouse.button, mouse.buttons, mouse.modifiers)
            else
                kterminal.simulateMousePress(coord.x, coord.y, mouse.button, mouse.buttons, mouse.modifiers)
        }
        onReleased: function(mouse) {
            var coord = correctDistortion(mouse.x, mouse.y);
            kterminal.simulateMouseRelease(coord.x, coord.y, mouse.button, mouse.buttons, mouse.modifiers);
        }
        onPositionChanged: function(mouse) {
            var coord = correctDistortion(mouse.x, mouse.y);
            kterminal.simulateMouseMove(coord.x, coord.y, mouse.button, mouse.buttons, mouse.modifiers);
        }

        function correctDistortion(x, y) {
            x = (x - margin) / width;
            y = (y - margin) / height;

            x = x * (1 + frameSize * 2) - frameSize;
            y = y * (1 + frameSize * 2) - frameSize;

            var cc = Qt.size(0.5 - x, 0.5 - y);
            var distortion = (cc.height * cc.height + cc.width * cc.width)
                    * terminalProfile.screenCurvature * appSettings.screenCurvatureSize
                    * terminalWindow.normalizedWindowScale;

            return Qt.point((x - cc.width  * (1+distortion) * distortion) * (kterminal.totalWidth),
                           (y - cc.height * (1+distortion) * distortion) * (kterminal.totalHeight))
        }
    }
    Pane {
        id: clipboardPrompt
        z: 2
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 12
        width: Math.min(420, parent.width - 24)
        visible: terminalContainer.isActive && ksession.clipboardWritePending
        property bool primarySelection: false
        property int byteCount: 0

        ColumnLayout {
            width: clipboardPrompt.availableWidth
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: clipboardPrompt.primarySelection
                    ? qsTr("This tab wants to write %1 bytes to the primary selection.").arg(clipboardPrompt.byteCount)
                    : qsTr("This tab wants to write %1 bytes to your clipboard.").arg(clipboardPrompt.byteCount)
            }
            Flow {
                Layout.fillWidth: true
                spacing: 6
                Button { text: qsTr("Deny"); onClicked: ksession.resolveClipboardWrite(false, false) }
                Button { text: qsTr("Allow Once"); onClicked: ksession.resolveClipboardWrite(true, false) }
                Button { text: qsTr("Allow for Session"); onClicked: ksession.resolveClipboardWrite(true, true) }
            }
        }
    }

    ShaderEffectSource{
        id: kterminalSource
        sourceItem: terminalSurface
        hideSource: true
        live: terminalContainer.renderingActive
        onLiveChanged: if (live) scheduleUpdate()
        wrapMode: ShaderEffectSource.Repeat
        visible: false
        textureSize: Qt.size(kterminal.totalWidth * scaleTexture, kterminal.totalHeight * scaleTexture)
    }

    Item {
        id: burnInContainer

        property int burnInScaling: scaleTexture * appSettings.burnInQuality

        width: Math.round(terminalProfile.lowResolutionFont
               ? kterminal.totalWidth * Math.max(1, burnInScaling)
               : kterminal.totalWidth * scaleTexture * appSettings.burnInQuality)

        height: Math.round(appSettings.lowResolutionFont
                ? kterminal.totalHeight * Math.max(1, burnInScaling)
                : kterminal.totalHeight * scaleTexture * appSettings.burnInQuality)


        BurnInEffect {
            id: burnInEffect
            terminalProfile: terminalContainer.terminalProfile
            inputSource: kterminalSource
            effectsTime: terminalContainer.effectsTime
            renderingActive: terminalContainer.renderingActive
        }
    }
}
