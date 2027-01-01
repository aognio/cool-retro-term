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
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: generalTab
    required property TerminalProfile terminalProfile

    component LaunchPreferences: GroupBox {
        id: preferences
        required property bool useLastProfile
        required property bool useLastDirectory
        signal profilePreferenceChanged(bool useLast)
        signal directoryPreferenceChanged(bool useLast)

        Layout.fillWidth: true
        padding: appSettings.defaultMargin

        GridLayout {
            anchors.fill: parent
            columns: 2
            Label { text: qsTr("Profile") }
            ComboBox {
                Layout.fillWidth: true
                Accessible.name: qsTr("%1: Profile").arg(preferences.title)
                model: [qsTr("Default profile"), qsTr("Last used profile")]
                currentIndex: preferences.useLastProfile ? 1 : 0
                onActivated: index => preferences.profilePreferenceChanged(index === 1)
            }
            Label { text: qsTr("Folder") }
            ComboBox {
                Layout.fillWidth: true
                Accessible.name: qsTr("%1: Folder").arg(preferences.title)
                model: [qsTr("Default directory"), qsTr("Last working directory")]
                currentIndex: preferences.useLastDirectory ? 1 : 0
                onActivated: index => preferences.directoryPreferenceChanged(index === 1)
            }
        }
    }

    LaunchPreferences {
        title: qsTr("New windows open with")
        useLastProfile: appSettings.newWindowUsesLastProfile
        useLastDirectory: appSettings.newWindowUsesLastDirectory
        onProfilePreferenceChanged: useLast => appSettings.newWindowUsesLastProfile = useLast
        onDirectoryPreferenceChanged: useLast => appSettings.newWindowUsesLastDirectory = useLast
    }

    LaunchPreferences {
        title: qsTr("New tabs open with")
        useLastProfile: appSettings.newTabUsesLastProfile
        useLastDirectory: appSettings.newTabUsesLastDirectory
        onProfilePreferenceChanged: useLast => appSettings.newTabUsesLastProfile = useLast
        onDirectoryPreferenceChanged: useLast => appSettings.newTabUsesLastDirectory = useLast
    }

    ProfileScopeGroupBox {
        caption: qsTr("Screen")
        panelWidth: settings_window.profileLabelWidth
        terminalProfile: generalTab.terminalProfile
        Layout.fillWidth: true
        padding: appSettings.defaultMargin
        GridLayout {
            anchors.fill: parent
            columns: 2
            Label { text: qsTr("Brightness") }
            SimpleSlider {
                onMoved: terminalProfile.brightness = value
                value: terminalProfile.brightness
            }
            Label { text: qsTr("Contrast") }
            SimpleSlider {
                onMoved: terminalProfile.contrast = value
                value: terminalProfile.contrast
            }
            Label { text: qsTr("Margin") }
            SimpleSlider {
                onMoved: terminalProfile._margin = value
                value: terminalProfile._margin
            }
            Label { text: qsTr("Radius") }
            SimpleSlider {
                onMoved: terminalProfile._screenRadius = value
                value: terminalProfile._screenRadius
            }
            Label { text: qsTr("Frame size") }
            SimpleSlider {
                onMoved: terminalProfile._frameSize = value
                value: terminalProfile._frameSize
            }
            Label {
                text: qsTr("Opacity")
                visible: !appSettings.isMacOS
            }
            SimpleSlider {
                onMoved: terminalProfile.windowOpacity = value
                value: terminalProfile.windowOpacity
                visible: !appSettings.isMacOS
            }
        }
    }
}
