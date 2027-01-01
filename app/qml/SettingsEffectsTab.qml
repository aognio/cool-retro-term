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
import QtQuick.Layouts 1.1

ColumnLayout {
    id: effectsTab
    required property TerminalProfile terminalProfile

    Layout.fillWidth: true
    Layout.fillHeight: true
    spacing: 2

    ProfileScopeGroupBox {
        caption: qsTr("Effects")
        panelWidth: settings_window.profileLabelWidth
        terminalProfile: effectsTab.terminalProfile
        Layout.fillWidth: true
        Layout.fillHeight: true
        padding: appSettings.defaultMargin

        ColumnLayout {
            anchors.fill: parent

            CheckableSlider {
                name: qsTr("Bloom")
                onNewValue: function(newValue) { terminalProfile.bloom = newValue }
                value: terminalProfile.bloom
            }
            CheckableSlider {
                name: qsTr("BurnIn")
                onNewValue: function(newValue) { terminalProfile.burnIn = newValue }
                value: terminalProfile.burnIn
            }
            CheckableSlider {
                name: qsTr("Static Noise")
                onNewValue: function(newValue) { terminalProfile.staticNoise = newValue }
                value: terminalProfile.staticNoise
            }
            CheckableSlider {
                name: qsTr("Jitter")
                onNewValue: function(newValue) { terminalProfile.jitter = newValue }
                value: terminalProfile.jitter
            }
            CheckableSlider {
                name: qsTr("Glow Line")
                onNewValue: function(newValue) { terminalProfile.glowingLine = newValue }
                value: terminalProfile.glowingLine
            }
            CheckableSlider {
                name: qsTr("Screen Curvature")
                onNewValue: function(newValue) { terminalProfile.screenCurvature = newValue }
                value: terminalProfile.screenCurvature
            }
            CheckableSlider {
                name: qsTr("Ambient Light")
                onNewValue: function(newValue) { terminalProfile.ambientLight = newValue }
                value: terminalProfile.ambientLight
            }
            CheckableSlider {
                name: qsTr("Flickering")
                onNewValue: function(newValue) { terminalProfile.flickering = newValue }
                value: terminalProfile.flickering
            }
            CheckableSlider {
                name: qsTr("Horizontal Sync")
                onNewValue: function(newValue) { terminalProfile.horizontalSync = newValue }
                value: terminalProfile.horizontalSync
            }
            CheckableSlider {
                name: qsTr("RGB Shift")
                onNewValue: function(newValue) { terminalProfile.rgbShift = newValue }
                value: terminalProfile.rgbShift
            }
            CheckableSlider {
                name: qsTr("Frame Shininess")
                onNewValue: function(newValue) { terminalProfile._frameShininess = newValue }
                value: terminalProfile._frameShininess
            }
        }
    }
}
