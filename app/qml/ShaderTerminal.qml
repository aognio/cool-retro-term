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
import Qt5Compat.GraphicalEffects

import "utils.js" as Utils

Item {
    id: shaderTerminal
    required property TerminalProfile terminalProfile
    property bool renderingActive: true
    property real effectsTime: 0
    property real normalizedWindowScale: 1
    property real frameRadiusScale: 1
    readonly property bool needsEffectClock: terminalProfile.flickering > 0 || terminalProfile.horizontalSync > 0 ||
        terminalProfile.glowingLine > 0 || terminalProfile.jitter > 0 || terminalProfile.staticNoise > 0 ||
        terminalProfile.burnIn > 0

    function dynamicFragmentPath() {
        var rasterMode = terminalProfile.rasterization;
        var burnInOn = terminalProfile.burnIn > 0 ? 1 : 0;
        var frameOn = terminalProfile.frameEnabled ? 1 : 0;
        var chromaOn = chromaColor > 0 || terminalProfile.preserveTerminalColors ? 1 : 0;
        return "qrc:/shaders/terminal_dynamic_raster" + rasterMode +
               "_burn" + burnInOn +
               "_frame" + frameOn +
               "_chroma" + chromaOn +
               ".frag.qsb";
    }

    function staticFragmentPath() {
        var rgbShiftOn = terminalProfile.rgbShift > 0 ? 1 : 0;
        var bloomOn = terminalProfile.bloom > 0 ? 1 : 0;
        var curvatureOn = (terminalProfile.screenCurvature > 0 || terminalProfile.frameSize > 0) ? 1 : 0;
        var shineOn = terminalProfile.frameShininess > 0 ? 1 : 0;
        return "qrc:/shaders/terminal_static_rgb" + rgbShiftOn +
               "_bloom" + bloomOn +
               "_curve" + curvatureOn +
               "_shine" + shineOn +
               ".frag.qsb";
    }

    property ShaderEffectSource source
    property BurnInEffect burnInEffect
    readonly property ShaderEffectSource bloomSource: bloomSourceLoader.item
    readonly property bool bloomActive: renderingActive && source !== null &&
                                       (terminalProfile.bloom > 0 || terminalProfile._frameShininess > 0)

    property color fontColor: terminalProfile.fontColor
    property color backgroundColor: terminalProfile.backgroundColor

    property real screenCurvature: terminalProfile.screenCurvature * appSettings.screenCurvatureSize * normalizedWindowScale
    property real frameSize: terminalProfile.frameSize * normalizedWindowScale

    // A negative phosphor mix selects native terminal RGB in the color-capable shader.
    readonly property real chromaColor: terminalProfile.preserveTerminalColors ? -1 : terminalProfile.chromaColor

    property real ambientLight: terminalProfile.ambientLight * 0.2

    property size virtualResolution
    property size screenResolution

    property real _screenDensity: Math.min(
        screenResolution.width / virtualResolution.width,
        screenResolution.height / virtualResolution.height
    )

    ShaderEffect {
        id: dynamicShader

        property ShaderEffectSource screenBuffer: frameBuffer
        property ShaderEffectSource burnInSource: burnInEffect.effectSource
        property ShaderEffectSource frameSource: terminalFrameLoader.item

        property color fontColor: parent.fontColor
        property color backgroundColor: parent.backgroundColor
        property real screenCurvature: parent.screenCurvature
        property real chromaColor: parent.chromaColor
        property real ambientLight: parent.ambientLight

        property real flickering: terminalProfile.flickering
        property real horizontalSync: terminalProfile.horizontalSync
        property real horizontalSyncStrength: Utils.lint(0.05, 0.35, horizontalSync)
        property real glowingLine: terminalProfile.glowingLine * 0.2

        // Fast burnin properties
        property real burnIn: terminalProfile.burnIn
        property real burnInLastUpdate: burnInEffect.lastUpdate
        property real burnInTime: burnInEffect.burnInFadeTime

        property real jitter: terminalProfile.jitter
        property size jitterDisplacement: Qt.size(0.007 * jitter, 0.002 * jitter)
        property real staticNoise: terminalProfile.staticNoise
        property size scaleNoiseSize: Qt.size((width * 0.75) / (noiseTexture.width * appSettings.windowScaling * terminalProfile.totalFontScaling),
                                              (height * 0.75) / (noiseTexture.height * appSettings.windowScaling * terminalProfile.totalFontScaling))

        property size virtualResolution: parent.virtualResolution

        // Rasterization might display oversamping issues if virtual resolution is close to physical display resolution.
        // We progressively disable rasterization from 4x up to 2x resolution.
        property real rasterizationIntensity: Utils.smoothstep(2.0, 4.0, _screenDensity)

        property real time: renderingActive && needsEffectClock ? effectsTime : 0
        property ShaderEffectSource noiseSource: noiseShaderSource

        property real frameSize: parent.frameSize
        property real frameShininess: terminalProfile.frameShininess
        property real bloom: parent.bloomSource ? terminalProfile.bloom * 2.5 : 0

        anchors.fill: parent
        visible: shaderTerminal.renderingActive
        blending: false

        Image {
            id: noiseTexture
            source: "images/allNoise512.png"
            width: 512
            height: 512
            fillMode: Image.Tile
            visible: false
        }
        ShaderEffectSource {
            id: noiseShaderSource
            sourceItem: noiseTexture
            wrapMode: ShaderEffectSource.Repeat
            visible: false
            smooth: true
        }

        vertexShader: "qrc:/shaders/terminal_dynamic.vert.qsb"
        fragmentShader: dynamicFragmentPath()

        onStatusChanged: if (log) console.log(log)
    }

    Loader {
        id: terminalFrameLoader

        active: renderingActive && terminalProfile.frameEnabled

        width: staticShader.width
        height: staticShader.height

        sourceComponent: ShaderEffectSource {

            sourceItem: terminalFrame
            hideSource: true
            visible: false
            format: ShaderEffectSource.RGBA

            TerminalFrame {
                id: terminalFrame
                terminalProfile: shaderTerminal.terminalProfile
                screenCurvature: shaderTerminal.screenCurvature
                frameSize: shaderTerminal.frameSize
                screenRadius: shaderTerminal.terminalProfile.screenRadius * shaderTerminal.frameRadiusScale
                blending: false
                anchors.fill: parent
            }
        }
    }

    ShaderEffect {
        id: staticShader

        width: parent.width * appSettings.windowScaling
        height: parent.height * appSettings.windowScaling

        property ShaderEffectSource source: parent.source
        property ShaderEffectSource bloomSource: parent.bloomSource

        property color fontColor: parent.fontColor
        property color backgroundColor: parent.backgroundColor
        property real bloom: bloomSource ? terminalProfile.bloom * 2.5 : 0

        property real screenCurvature: parent.screenCurvature

        property real rgbShift: terminalProfile.rgbShift * (4.0 / width) * terminalProfile.totalFontScaling

        property real screen_brightness: Utils.lint(0.5, 1.5, terminalProfile.brightness)
        property real frameShininess: terminalProfile.frameShininess
        property real frameSize: parent.frameSize

        blending: false
        visible: false

        vertexShader: "qrc:/shaders/terminal_static.vert.qsb"
        fragmentShader: staticFragmentPath()

        onStatusChanged: if (log) console.log(log)
    }

    Loader {
        id: bloomEffectLoader
        active: shaderTerminal.bloomActive
        asynchronous: true
        width: parent.width * appSettings.bloomQuality
        height: parent.height * appSettings.bloomQuality

        sourceComponent: FastBlur {
            radius: Utils.lint(16, 64, appSettings.bloomQuality)
            source: shaderTerminal.source
            transparentBorder: true
        }
    }

    Loader {
        id: bloomSourceLoader
        active: shaderTerminal.bloomActive
        asynchronous: true
        sourceComponent: ShaderEffectSource {
            sourceItem: bloomEffectLoader.item
            wrapMode: ShaderEffectSource.Repeat
            hideSource: true
            smooth: true
            visible: false
        }
    }

    ShaderEffectSource {
        id: frameBuffer
        live: shaderTerminal.renderingActive
        onLiveChanged: if (live) scheduleUpdate()
        visible: false
        sourceItem: staticShader
        hideSource: true
    }
}
