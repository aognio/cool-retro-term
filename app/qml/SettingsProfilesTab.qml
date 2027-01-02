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
import QtQuick.Controls 2.4
import QtQuick.Layouts 1.1
import QtQuick.Dialogs

ColumnLayout {
    id: profilesTab
    required property TerminalProfile terminalProfile

    function loadProfile(index) {
        appSettings.loadSavedProfile(index, terminalProfile)
    }

    function setAsDefault(index) {
        appSettings.loadSavedProfile(index, appSettings.defaultProfile)
    }

    function isDefaultProfile(index) {
        if (index < 0 || index >= appSettings.profilesList.count)
            return false

        if (appSettings.defaultProfile.savedProfileId !== appSettings.profileIdAt(index))
            return false

        var profileSettings = JSON.parse(appSettings.profileSettingsAt(index))
        var defaultSettings = appSettings.defaultProfileSnapshot()
        for (var key of Object.keys(profileSettings)) {
            if (appSettings.defaultProfile.fields[key] === undefined && key !== "clipboardPolicy")
                continue
            if (defaultSettings[key] !== profileSettings[key])
                return false
        }
        return true
    }

    GroupBox {
        Layout.fillWidth: true
        Layout.fillHeight: true
        title: qsTr("Current Tab Profiles — %n and counting…", "", appSettings.profilesList.count)
        padding: appSettings.defaultMargin
        RowLayout {
            anchors.fill: parent
            ListView {
                id: profilesView
                Layout.fillWidth: true
                Layout.fillHeight: true
                model: appSettings.profilesList
                clip: true
                activeFocusOnTab: true
                Accessible.name: qsTr("Saved profiles")
                ScrollBar.vertical: ScrollBar { }
                Keys.onReturnPressed: profilesTab.loadProfile(currentIndex)
                Keys.onEnterPressed: profilesTab.loadProfile(currentIndex)
                ProfileHoverPreview {
                    id: profilesHover
                    parent: profilesView
                    list: profilesView
                    overlayParent: settings_window.contentItem
                    profileAt: index => appSettings.savedProfiles[index]
                }
                delegate: ItemDelegate {
                    width: ListView.view.width
                    text: model.text
                    highlighted: ListView.isCurrentItem
                    onPressed: profilesHover.dismiss()
                    onClicked: profilesView.currentIndex = index
                    onDoubleClicked: profilesTab.loadProfile(index)
                }
            }
            ColumnLayout {
                Layout.fillHeight: true
                Layout.fillWidth: false
                Button {
                    Layout.fillWidth: true
                    text: qsTr("Save")
                    onClicked: {
                        insertname.profileName = ""
                        insertname.show()
                    }
                }
                Button {
                    Layout.fillWidth: true
                    property alias currentIndex: profilesView.currentIndex
                    enabled: currentIndex >= 0
                    text: qsTr("Load")
                    onClicked: profilesTab.loadProfile(currentIndex)
                }
                Button {
                    Layout.fillWidth: true
                    property alias currentIndex: profilesView.currentIndex
                    enabled: currentIndex >= 0 && !profilesTab.isDefaultProfile(currentIndex)
                    text: qsTr("Set as Default")
                    onClicked: profilesTab.setAsDefault(currentIndex)
                }
                Button {
                    Layout.fillWidth: true
                    text: qsTr("Remove")
                    property alias currentIndex: profilesView.currentIndex

                    enabled: currentIndex >= 0 && !appSettings.profilesList.get(
                                 currentIndex).builtin
                    onClicked: appSettings.removeCustomProfile(currentIndex)
                }
                Item {
                    // Spacing
                    Layout.fillHeight: true
                }
                Button {
                    Layout.fillWidth: true
                    text: qsTr("Import")
                    onClicked: {
                        fileDialog.selectExisting = true
                        fileDialog.callBack = function (url) {
                            loadFile(url)
                        }
                        fileDialog.open()
                    }
                    function loadFile(url) {
                        try {
                            if (appSettings.verbose)
                                console.log("Loading file: " + url)

                            var profileObject = JSON.parse(fileIO.read(url))
                            var name = profileObject.name

                            if (!name)
                                throw "Profile doesn't have a name"

                            var version = profileObject.version
                                    !== undefined ? profileObject.version : 1
                            if (version !== appSettings.profileVersion)
                                throw "This profile is not supported on this version of CRT."

                            delete profileObject.name
                            // Import appearance, never a remote clipboard grant.
                            delete profileObject.clipboardPolicy

                            appSettings.appendCustomProfile(name,
                                                            JSON.stringify(
                                                                profileObject))
                        } catch (err) {
                            messageDialog.text = qsTr(err)
                            messageDialog.open()
                        }
                    }
                }
                Button {
                    property alias currentIndex: profilesView.currentIndex

                    Layout.fillWidth: true

                    text: qsTr("Export")
                    enabled: currentIndex >= 0 && !appSettings.profilesList.get(
                                 currentIndex).builtin
                    onClicked: {
                        fileDialog.selectExisting = false
                        fileDialog.callBack = function (url) {
                            storeFile(url)
                        }
                        fileDialog.open()
                    }
                    function storeFile(url) {
                        try {
                            var urlString = url.toString()

                            // Fix the extension if it's missing.
                            var extension = urlString.substring(
                                        urlString.length - 5, urlString.length)
                            var urlTail = (extension === ".json" ? "" : ".json")
                            url += urlTail

                            if (true)
                                console.log("Storing file: " + url)

                            var profileObject = appSettings.profilesList.get(
                                        currentIndex)
                            var profileSettings = JSON.parse(
                                        profileObject.obj_string)
                            profileSettings["name"] = profileObject.text
                            profileSettings["version"] = appSettings.profileVersion
                            delete profileSettings.clipboardPolicy

                            var result = fileIO.write(url, JSON.stringify(
                                                          profileSettings,
                                                          undefined, 2))
                            if (!result)
                                throw "The file could not be written."
                        } catch (err) {
                            console.log(err)
                            messageDialog.text = qsTr(
                                        "There has been an error storing the file.")
                            messageDialog.open()
                        }
                    }
                }
            }
        }
    }

    // DIALOGS ////////////////////////////////////////////////////////////////
    InsertNameDialog {
        id: insertname
        onNameSelected: {
            var settings = terminalProfile.snapshot()
            settings.profileFontScale = terminalProfile.fontScaling / appSettings.fontScaling
            appSettings.appendCustomProfile(name, appSettings.stringify(settings))
        }
    }
    MessageDialog {
        id: messageDialog
        title: qsTr("File Error")
        buttons: MessageDialog.Ok
        onAccepted: {
            messageDialog.close()
        }
    }
    Loader {
        property var callBack
        property bool selectExisting: false
        id: fileDialog

        sourceComponent: FileDialog {
            nameFilters: ["Json files (*.json)"]
            fileMode: fileDialog.selectExisting ? FileDialog.OpenFile : FileDialog.SaveFile
            onAccepted: callBack(selectedFile)
        }

        onSelectExistingChanged: reload()

        function open() {
            item.open()
        }

        function reload() {
            active = false
            active = true
        }
    }
}
