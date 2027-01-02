// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQml.Models
import ".." as CRT

Menu {
    id: launchMenu
    required property Action defaultAction
    property bool usesLastProfile: false
    required property Item dialogParent
    required property var profileLibrary
    readonly property bool hasOverflow: profileLibrary.savedProfiles.length > profileLibrary.launchProfiles.length
    signal profileChosen(var profile)

    title: defaultAction.text

    MenuItem {
        action: launchMenu.defaultAction
        text: launchMenu.usesLastProfile ? qsTr("Last Used Profile") : qsTr("Default")
    }
    MenuSeparator { }
    Instantiator {
        model: launchMenu.profileLibrary.launchProfiles.length
        delegate: MenuItem {
            required property int index
            readonly property var profile: launchMenu.profileLibrary.launchProfiles[index]
            text: profile?.name ?? ""
            onTriggered: launchMenu.profileChosen(profile)
        }
        onObjectAdded: (index, object) => launchMenu.insertItem(index + 2, object)
        onObjectRemoved: (index, object) => launchMenu.removeItem(object)
    }
    MenuSeparator { visible: launchMenu.hasOverflow }
    MenuItem {
        text: qsTr("More Profiles…")
        visible: launchMenu.hasOverflow
        onTriggered: Qt.callLater(picker.open)
    }

    Dialog {
        id: picker
        parent: launchMenu.dialogParent
        anchors.centerIn: parent
        width: Math.min(420, parent.width - 24)
        height: Math.min(460, parent.height - 24)
        title: launchMenu.title
        modal: true

        function openSelected() {
            if (profileList.currentIndex >= 0)
                accept()
        }

        onOpened: {
            search.clear()
            profileList.currentIndex = profileList.count > 0 ? 0 : -1
            search.forceActiveFocus()
        }
        onAccepted: {
            var profile = profileList.model[profileList.currentIndex]
            if (profile)
                launchMenu.profileChosen(profile)
        }

        ColumnLayout {
            anchors.fill: parent
            TextField {
                id: search
                Layout.fillWidth: true
                placeholderText: qsTr("Search profiles")
                Accessible.name: placeholderText
                onAccepted: picker.openSelected()
                Keys.onDownPressed: profileList.forceActiveFocus()
            }
            ListView {
                id: profileList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                activeFocusOnTab: count > 0
                model: {
                    var query = search.text.trim().toLowerCase()
                    return launchMenu.profileLibrary.savedProfiles.filter(profile => profile.name.toLowerCase().includes(query))
                }
                onModelChanged: currentIndex = model.length > 0 ? 0 : -1
                Keys.onReturnPressed: picker.openSelected()
                Keys.onEnterPressed: picker.openSelected()
                ScrollBar.vertical: ScrollBar { }
                CRT.ProfileHoverPreview {
                    id: pickerHover
                    parent: profileList
                    list: profileList
                    overlayParent: picker.contentItem
                    profileAt: index => profileList.model[index]
                }
                delegate: ItemDelegate {
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    text: modelData.name
                    highlighted: ListView.isCurrentItem
                    onPressed: pickerHover.dismiss()
                    onClicked: profileList.currentIndex = index
                    onDoubleClicked: picker.openSelected()
                }
                Label {
                    anchors.centerIn: parent
                    visible: profileList.count === 0
                    text: qsTr("No matching profiles")
                }
            }
        }

        footer: DialogButtonBox {
            Button {
                text: qsTr("Open")
                enabled: profileList.currentIndex >= 0
                DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
            }
            Button {
                text: qsTr("Cancel")
                DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
            }
        }
    }
}
