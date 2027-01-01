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
import QtQml.Models

Item {
    id: tabsRoot

    property var initialProfile: null
    required property string initialWorkingDirectory
    readonly property int innerPadding: 6
    readonly property var currentTab: currentIndex >= 0 && currentIndex < tabsModel.count ? tabsModel.get(currentIndex) : null
    readonly property string currentTitle: currentTab && currentTab.title ? currentTab.title : "cool-retro-term"
    readonly property TerminalProfile currentProfile: currentTab ? currentTab.profileState : null
    property alias currentIndex: tabBar.currentIndex
    readonly property int count: tabsModel.count
    readonly property Item currentTerminal: stack.children.find(child => child instanceof TerminalContainer && child.isActive) ?? null
    readonly property size terminalSize: currentTerminal ? currentTerminal.terminalSize : Qt.size(0, 0)

    function normalizeTitle(rawTitle) {
        if (rawTitle === undefined || rawTitle === null) {
            return ""
        }
        return String(rawTitle).trim()
    }

    function zoomCurrentTab(step) {
        if (!currentProfile)
            return
        var profileDefaultScaling = appSettings.fontScaling * currentProfile.profileFontScale
        var scaling = Math.max(appSettings.minimumFontScaling,
                               Math.min(currentProfile.fontScaling + step, appSettings.maximumFontScaling))
        currentProfile.fontZoomOffset = scaling - profileDefaultScaling
    }

    function currentWorkingDirectory() {
        return currentTerminal ? currentTerminal.currentWorkingDirectory() : ""
    }

    function addTab(savedProfile = null) {
        var profile = savedProfile ?? (appSettings.newTabUsesLastProfile ? appSettings.lastUsedProfile() : null)
        var useLastDirectory = appSettings.newTabUsesLastDirectory
        var directory = appSettings.launchDirectory(useLastDirectory, useLastDirectory ? currentWorkingDirectory() : "")
        openTab(profile, directory)
    }

    function openTab(savedProfile, directory) {
        var profile = profileFactory.createObject(tabsRoot)
        if (!profile)
            return
        if (savedProfile) {
            appSettings.applySavedProfile(savedProfile, profile)
        } else {
            profile.apply(appSettings.defaultProfileSnapshot())
            profile.savedProfileId = appSettings.defaultProfile.savedProfileId
        }
        tabsModel.append({ title: "", profileState: profile, workingDirectory: directory })
        tabBar.currentIndex = tabsModel.count - 1
    }

    function closeTab(index) {
        if (tabsModel.count <= 1) {
            terminalWindow.close()
            return
        }

        if (index < 0 || index >= tabsModel.count)
            return
        var profile = tabsModel.get(index).profileState
        var previousIndex = tabBar.currentIndex
        tabsModel.remove(index)
        tabBar.currentIndex = Math.min(previousIndex - (index < previousIndex ? 1 : 0), tabsModel.count - 1)
        profile.destroy()
    }

    ListModel {
        id: tabsModel
    }

    Component {
        id: profileFactory
        TerminalProfile {
            fontScaling: Math.max(appSettings.minimumFontScaling,
                                  Math.min(appSettings.fontScaling * profileFontScale + fontZoomOffset,
                                           appSettings.maximumFontScaling))
        }
    }

    Component.onCompleted: openTab(initialProfile, initialWorkingDirectory)

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle {
            id: tabRow
            Layout.fillWidth: true
            height: rowLayout.implicitHeight
            color: palette.window
            visible: tabsModel.count > 1

            RowLayout {
                id: rowLayout
                anchors.fill: parent
                spacing: 0

                TabBar {
                    id: tabBar
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    focusPolicy: Qt.NoFocus

                    Repeater {
                        model: tabsModel
                        TabButton {
                            id: tabButton
                            contentItem: RowLayout {
                                anchors.fill: parent
                                anchors { leftMargin: innerPadding; rightMargin: innerPadding }
                                spacing: innerPadding

                                Label {
                                    text: model.title
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                }

                                ToolButton {
                                    text: "\u00d7"
                                    focusPolicy: Qt.NoFocus
                                    padding: innerPadding
                                    Layout.alignment: Qt.AlignVCenter
                                    onClicked: tabsRoot.closeTab(index)
                                }
                            }
                        }
                    }
                }

                ToolButton {
                    id: addTabButton
                    text: "+"
                    focusPolicy: Qt.NoFocus
                    Layout.fillHeight: true
                    padding: innerPadding
                    Layout.alignment: Qt.AlignVCenter
                    onClicked: tabsRoot.addTab()
                }
            }
        }

        StackLayout {
            id: stack
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: tabBar.currentIndex

            Repeater {
                model: tabsModel
                TerminalContainer {
                    required property int index
                    required property TerminalProfile profileState
                    required property string workingDirectory
                    terminalProfile: profileState
                    initialWorkingDirectory: workingDirectory
                    property bool shouldHaveFocus: terminalWindow.active && StackLayout.isCurrentItem
                    isActive: StackLayout.isCurrentItem
                    onShouldHaveFocusChanged: {
                        if (shouldHaveFocus) {
                            activate()
                        }
                    }
                    onTitleChanged: tabsModel.setProperty(index, "title", normalizeTitle(title))
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    onSessionFinished: tabsRoot.closeTab(index)
                }
            }
        }
    }
}
