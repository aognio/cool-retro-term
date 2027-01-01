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
import QtQuick.Controls 2.1
import QtQuick.Window 2.1
import QtQuick.Layouts 1.3
import QtQuick.Dialogs

ApplicationWindow {
    readonly property real tabButtonPadding: 10
    readonly property real panelMargin: 16
    // Reserve room for the scroll bar without depending on the title's implicit width.
    readonly property real profileLabelWidth: width - 2 * panelMargin - 16

    id: settings_window
    required property TerminalProfile terminalProfile
    title: qsTr("Settings")
    width: 640
    height: 520

    Item {
        anchors { fill: parent; }

        TabBar {
            id: bar
            anchors { left: parent.left; right: parent.right; top: parent.top; }
            TabButton {
                padding: tabButtonPadding
                text: qsTr("General")
            }
            TabButton {
                padding: tabButtonPadding
                text: qsTr("Profiles")
            }
            TabButton {
                padding: tabButtonPadding
                text: qsTr("Terminal")
            }
            TabButton {
                padding: tabButtonPadding
                text: qsTr("Effects")
            }
            TabButton {
                padding: tabButtonPadding
                text: qsTr("Advanced")
            }
        }

        StackLayout {
            anchors {
                top: bar.bottom
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: settings_window.panelMargin
            }

            currentIndex: bar.currentIndex

            ScrollView {
                id: generalScroll
                contentWidth: availableWidth
                SettingsGeneralTab {
                    width: generalScroll.availableWidth
                    terminalProfile: settings_window.terminalProfile
                }
            }
            SettingsProfilesTab { terminalProfile: settings_window.terminalProfile }
            ScrollView {
                id: terminalScroll
                contentWidth: availableWidth
                SettingsTerminalTab {
                    width: terminalScroll.availableWidth
                    terminalProfile: settings_window.terminalProfile
                }
            }
            SettingsEffectsTab { terminalProfile: settings_window.terminalProfile }
            ScrollView {
                id: advancedScroll
                contentWidth: availableWidth
                SettingsAdvancedTab {
                    width: advancedScroll.availableWidth
                    terminalProfile: settings_window.terminalProfile
                }
            }
        }
    }
}
