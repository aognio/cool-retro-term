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
import QtQuick.Controls 2.3

MenuBar {
    id: defaultMenuBar
    visible: appSettings.isMacOS || appSettings.showMenubar

    Menu {
        title: qsTr("File")
        SessionLaunchMenu {
            defaultAction: newWindowAction
            usesLastProfile: appSettings.newWindowUsesLastProfile
            dialogParent: terminalWindow.contentItem
            profileLibrary: appSettings
            onProfileChosen: profile => appRoot.createWindowFrom(terminalWindow, profile)
        }
        SessionLaunchMenu {
            defaultAction: newTabAction
            usesLastProfile: appSettings.newTabUsesLastProfile
            dialogParent: terminalWindow.contentItem
            profileLibrary: appSettings
            onProfileChosen: profile => terminalWindow.createTabWithProfile(profile)
        }
        MenuItem { action: closeTabAction }
        MenuSeparator { }
        MenuItem { action: quitAction }
    }
    Menu {
        title: qsTr("Edit")
        MenuItem { action: copyAction }
        MenuItem { action: pasteAction }
        MenuItem { action: localSelectionAction }
        MenuSeparator {}
        MenuItem { action: showsettingsAction }
    }
    Menu {
        id: viewMenu
        title: qsTr("View")
        Instantiator {
            model: !appSettings.isMacOS ? 1 : 0
            delegate: MenuItem { action: fullscreenAction }
            onObjectAdded: (index, object) => viewMenu.insertItem(index, object)
            onObjectRemoved: (index, object) => viewMenu.removeItem(object)
        }
        MenuItem { action: zoomIn }
        MenuItem { action: zoomOut }
    }
    Menu {
        id: profilesMenu
        title: qsTr("Profiles")
        Instantiator {
            model: appSettings.profilesList
            delegate: MenuItem {
                text: model.text
                onTriggered: terminalWindow.applySavedProfile(index)
            }
            onObjectAdded: (index, object) => profilesMenu.insertItem(index, object)
            onObjectRemoved: (index, object) => profilesMenu.removeItem(object)
        }
        MenuSeparator { }
        MenuItem { action: setDefaultProfileAction }
        MenuItem { action: setProfileFontSizeAction }
    }
    Menu {
        title: qsTr("Help")
        MenuItem {
            action: showAboutAction
        }
    }
}
