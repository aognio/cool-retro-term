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
import QtQml 2.0

import "Components"

ColumnLayout {
    id: advancedTab
    required property TerminalProfile terminalProfile

    GroupBox {
        id: miscellaneousGroup
        Layout.fillWidth: true
        Layout.fillHeight: true
        title: qsTr("Miscellaneous")
        padding: appSettings.defaultMargin

        ColumnLayout {
            anchors.fill: parent
            CheckBox {
                id: useCustomCommand
                text: qsTr("Use custom command instead of shell at startup")
                checked: appSettings.useCustomCommand
                onCheckedChanged: appSettings.useCustomCommand = checked
            }
            TextField {
                id: customCommand
                Layout.fillWidth: true
                text: appSettings.customCommand
                enabled: useCustomCommand.checked
                onEditingFinished: appSettings.customCommand = text

                // Save text even if user forgets to press enter or unfocus
                function saveSetting() {
                    appSettings.customCommand = text
                }
                Component.onCompleted: settings_window.closing.connect(
                                           saveSetting)
            }
            CheckBox {
                id: blinkingCursor
                Layout.fillWidth: true
                text: cursorScope.fittedText
                checked: terminalProfile.blinkingCursor
                onClicked: terminalProfile.blinkingCursor = checked

                ProfileScopeText {
                    id: cursorScope
                    terminalProfile: advancedTab.terminalProfile
                    caption: qsTr("Blinking Cursor")
                    font: blinkingCursor.font
                    widthBudget: settings_window.profileLabelWidth - miscellaneousGroup.leftPadding - miscellaneousGroup.rightPadding
                                 - (blinkingCursor.indicator?.width ?? 0) - blinkingCursor.spacing
                }
            }
            CheckBox {
                id: showMenubar
                text: qsTr("Show Menubar")
                enabled: !appSettings.isMacOS
                checked: appSettings.showMenubar
                onCheckedChanged: appSettings.showMenubar = checked
            }
            RowLayout {
                Label { text: qsTr("Profiles in New Window and New Tab menus") }
                SpinBox {
                    from: 1
                    to: appSettings.maximumProfileMenuLimit
                    editable: true
                    value: appSettings.profileMenuLimit
                    onValueModified: appSettings.profileMenuLimit = value
                    Accessible.name: qsTr("Profiles in New Window and New Tab menus")
                }
            }
        }
    }

    GroupBox {
        Layout.fillWidth: true
        title: qsTr("Terminal Interaction")
        padding: appSettings.defaultMargin

        ColumnLayout {
            anchors.fill: parent
            CheckBox {
                text: qsTr("Enable Local Selection Mode in new tabs")
                checked: appSettings.defaultLocalSelectionMode
                onClicked: appSettings.defaultLocalSelectionMode = checked
            }
            CheckBox {
                text: qsTr("Always scroll local history with the mouse wheel")
                checked: appSettings.localScrollbackOnly
                onClicked: appSettings.localScrollbackOnly = checked
            }
            CheckBox {
                text: qsTr("Copy text to the clipboard when selected")
                checked: appSettings.copyOnSelect
                onClicked: appSettings.copyOnSelect = checked
            }
            RowLayout {
                Label { text: qsTr("Local Selection shortcut") }
                TextField {
                    Layout.fillWidth: true
                    text: appSettings.localSelectionShortcut
                    placeholderText: qsTr("Leave empty to disable")
                    onEditingFinished: appSettings.localSelectionShortcut = text.trim()
                }
            }
        }
    }

    GroupBox {
        id: clipboardGroup
        title: qsTr("Remote Clipboard (OSC 52)")
        Layout.fillWidth: true
        padding: appSettings.defaultMargin

        GridLayout {
            id: clipboardLayout
            anchors.fill: parent
            columns: 2
            Label {
                id: policyLabel
                text: policyScope.fittedText

                ProfileScopeText {
                    id: policyScope
                    terminalProfile: advancedTab.terminalProfile
                    caption: qsTr("Policy")
                    font: policyLabel.font
                    widthBudget: settings_window.profileLabelWidth - clipboardGroup.leftPadding - clipboardGroup.rightPadding
                                 - policyBox.implicitWidth - clipboardLayout.columnSpacing
                }
            }
            ComboBox {
                id: policyBox
                Layout.fillWidth: true
                model: [qsTr("Deny"), qsTr("Ask"), qsTr("Allow Writes Only")]
                currentIndex: terminalProfile.clipboardPolicy
                onActivated: terminalProfile.clipboardPolicy = currentIndex
                Accessible.name: qsTr("Remote clipboard policy for the current tab")
            }
            Label { text: qsTr("Maximum write size (KiB)") }
            SpinBox {
                from: 1
                to: 16384
                editable: true
                value: appSettings.osc52MaxKiB
                onValueModified: appSettings.osc52MaxKiB = value
                Accessible.name: qsTr("Maximum remote clipboard write size in KiB")
            }
        }
    }

    GroupBox {
        title: qsTr("Performance")
        Layout.fillWidth: true
        Layout.fillHeight: true
        padding: appSettings.defaultMargin
        GridLayout {
            anchors.fill: parent
            columns: 4

            Label {
                text: qsTr("Effects FPS")
            }
            Slider {
                Layout.fillWidth: true
                Layout.columnSpan: 2
                id: effectsFpsSlider
                onValueChanged: appSettings.effectsFrameSkip = Math.round(value)
                stepSize: 1
                enabled: true
                from: 5
                to: 1
                value: appSettings.effectsFrameSkip
            }

            SizedLabel {
                text: Math.round(100 / Math.max(1, Math.round(effectsFpsSlider.value))) + "%"
            }
            Label {
                text: qsTr("Texture Quality")
            }
            Slider {
                id: txtslider
                Layout.fillWidth: true
                Layout.columnSpan: 2
                onValueChanged: appSettings.windowScaling = value
                stepSize: 0.05
                enabled: true
                from: 0.25
                value: appSettings.windowScaling
            }
            SizedLabel {
                text: Math.round(txtslider.value * 100) + "%"
            }

            Label {
                text: qsTr("Bloom Quality")
            }
            Slider {
                Layout.fillWidth: true
                Layout.columnSpan: 2
                id: bloomSlider
                onValueChanged: appSettings.bloomQuality = value
                stepSize: 0.05
                enabled: true
                from: 0.25
                value: appSettings.bloomQuality
            }
            SizedLabel {
                text: Math.round(bloomSlider.value * 100) + "%"
            }

            Label {
                text: qsTr("BurnIn Quality")
            }
            Slider {
                Layout.fillWidth: true
                id: burnInSlider
                Layout.columnSpan: 2
                onValueChanged: appSettings.burnInQuality = value
                stepSize: 0.05
                enabled: true
                from: 0.25
                value: appSettings.burnInQuality
            }
            SizedLabel {
                text: Math.round(burnInSlider.value * 100) + "%"
            }
        }
    }
}
