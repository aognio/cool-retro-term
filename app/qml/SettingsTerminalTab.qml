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
import QtQuick.Layouts 1.1
import QtQml 2.0

import "Components"

ColumnLayout {
    id: terminalTab
    required property TerminalProfile terminalProfile

    ProfileScopeGroupBox {
        caption: qsTr("Font")
        panelWidth: settings_window.profileLabelWidth
        terminalProfile: terminalTab.terminalProfile
        Layout.fillWidth: true
        Layout.fillHeight: true
        padding: appSettings.defaultMargin
        GridLayout {
            anchors.fill: parent
            columns: 2
            Label {
                text: qsTr("Source")
            }
            RowLayout {
                Layout.fillWidth: true
                RadioButton {
                    text: qsTr("Bundled")
                    checked: terminalProfile.fontSource === terminalProfile.bundled_fonts
                    onClicked: {
                        terminalProfile.fontSource = terminalProfile.bundled_fonts
                    }
                }
                RadioButton {
                    text: qsTr("System")
                    checked: terminalProfile.fontSource === terminalProfile.system_fonts
                    onClicked: {
                        terminalProfile.fontSource = terminalProfile.system_fonts
                    }
                }
            }
            Label {
                text: qsTr("Rendering")
                enabled: terminalProfile.fontSource === terminalProfile.bundled_fonts
            }
            ComboBox {
                id: renderingBox

                property string selectedElement: model[currentIndex]

                Layout.fillWidth: true
                model: [qsTr("Default"), qsTr("Scanlines"), qsTr("Pixels"), qsTr("Sub-Pixels"), qsTr("Modern")]
                currentIndex: terminalProfile.rasterization
                onActivated: terminalProfile.rasterization = currentIndex
                enabled: terminalProfile.fontSource === terminalProfile.bundled_fonts
            }
            Label {
                text: qsTr("Name")
            }
            ComboBox {
                id: fontChanger
                Layout.fillWidth: true
                model: terminalProfile.filteredFontList
                textRole: "text"
                onActivated: {
                    var font = terminalProfile.filteredFontList.get(currentIndex)

                    // If selecting a high-res font while not in Modern mode,
                    // switch to Modern to render at full resolution.
                    if (!font.lowResolutionFont && terminalProfile.rasterization !== terminalProfile.modern_rasterization) {
                        terminalProfile.rasterization = terminalProfile.modern_rasterization
                    }
                    // If selecting a low-res font while in Modern mode, switch back to default.
                    if (font.lowResolutionFont && terminalProfile.rasterization === terminalProfile.modern_rasterization) {
                        terminalProfile.rasterization = terminalProfile.no_rasterization
                    }

                    terminalProfile.fontName = font.name
                }
                function updateIndex() {
                    if (!model)
                        return
                    for (var i = 0; i < model.count; i++) {
                        var font = model.get(i)
                        if (font.name === terminalProfile.fontName) {
                            currentIndex = i
                            return
                        }
                    }
                    currentIndex = 0
                }
                Connections {
                    target: terminalProfile.fontManager

                    onTerminalFontChanged: {
                        fontChanger.updateIndex()
                    }

                    onFilteredFontListChanged: {
                        fontChanger.updateIndex()
                    }
                }
                onModelChanged: updateIndex()
                Component.onCompleted: updateIndex()
            }
            Label {
                text: qsTr("Font Width")
            }
            RowLayout {
                Layout.fillWidth: true
                Slider {
                    Layout.fillWidth: true
                    id: widthChanger
                    onMoved: terminalProfile.fontWidth = value
                    value: terminalProfile.fontWidth
                    stepSize: 0.05
                    from: 0.5
                    to: 1.5
                }
                SizedLabel {
                    text: Math.round(widthChanger.value * 100) + "%"
                }
            }
            Label {
                text: qsTr("Line Spacing")
            }
            RowLayout {
                Layout.fillWidth: true
                Slider {
                    Layout.fillWidth: true
                    id: lineSpacingChanger
                    onMoved: terminalProfile.lineSpacing = value
                    value: terminalProfile.lineSpacing
                    stepSize: 0.01
                    from: 0.0
                    to: 1.0
                }
                SizedLabel {
                    text: Math.round(lineSpacingChanger.value * 100) + "%"
                }
            }
        }
    }
    ProfileScopeGroupBox {
        caption: qsTr("Colors")
        panelWidth: settings_window.profileLabelWidth
        terminalProfile: terminalTab.terminalProfile
        Layout.fillWidth: true
        Layout.fillHeight: true
        padding: appSettings.defaultMargin
        ColumnLayout {
            anchors.fill: parent
            ColumnLayout {
                Layout.fillWidth: true
                CheckBox {
                    text: qsTr("Preserve Terminal Colors")
                    checked: terminalProfile.preserveTerminalColors
                    onToggled: terminalProfile.preserveTerminalColors = checked
                }
                CheckableSlider {
                    name: qsTr("Chroma Color")
                    enabled: !terminalProfile.preserveTerminalColors
                    onNewValue: function(newValue) { terminalProfile.chromaColor = newValue }
                    value: terminalProfile.chromaColor
                }
                CheckableSlider {
                    name: qsTr("Saturation Color")
                    onNewValue: function(newValue) { terminalProfile.saturationColor = newValue }
                    value: terminalProfile.saturationColor
                    enabled: !terminalProfile.preserveTerminalColors && terminalProfile.chromaColor !== 0
                }
            }
            RowLayout {
                Layout.fillWidth: true
                ColorButton {
                    name: qsTr("Font")
                    height: 50
                    Layout.fillWidth: true
                    onColorSelected: terminalProfile._fontColor = color
                    color: terminalProfile._fontColor
                }
                ColorButton {
                    name: qsTr("Background")
                    height: 50
                    Layout.fillWidth: true
                    onColorSelected: terminalProfile._backgroundColor = color
                    color: terminalProfile._backgroundColor
                }
                ColorButton {
                    name: qsTr("Frame")
                    height: 50
                    Layout.fillWidth: true
                    onColorSelected: terminalProfile._frameColor = color
                    color: terminalProfile._frameColor
                }
            }
        }
    }
    GroupBox {
        title: qsTr("Font Scaling (Applies to all profiles)")
        Layout.fillWidth: true
        padding: appSettings.defaultMargin
        RowLayout {
            anchors.fill: parent
            Label { text: qsTr("Default Scaling") }
            Slider {
                id: fontScalingChanger
                Layout.fillWidth: true
                onMoved: appSettings.fontScaling = value
                value: appSettings.fontScaling
                stepSize: 0.05
                from: appSettings.minimumFontScaling
                to: appSettings.maximumFontScaling
                Accessible.name: qsTr("Default font scaling for all profiles")
            }
            SizedLabel {
                text: Math.round(fontScalingChanger.value * 100) + "%"
            }
        }
    }
}
