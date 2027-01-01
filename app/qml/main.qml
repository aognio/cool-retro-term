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

import "menus"

QtObject {
    id: appRoot

    property ApplicationSettings appSettings: ApplicationSettings {
        onInitializedSettings: profileFromCommandLine => appRoot.createStartupWindow(profileFromCommandLine)
    }

    property TimeManager timeManager: TimeManager {
        enableTimer: windowsModel.count > 0
    }

    property AboutDialog aboutDialog: AboutDialog {
        visible: false
    }

    property Component windowComponent: Component {
        TerminalWindow { }
    }

    property ListModel windowsModel: ListModel { }
    property TerminalWindow lastTerminalWindow: null

    function createStartupWindow(profileFromCommandLine) {
        var savedProfile = !profileFromCommandLine && appSettings.newWindowUsesLastProfile
                ? appSettings.lastUsedProfile() : null
        var directory = Qt.application.arguments.includes("--workdir") ? workdir
                : appSettings.launchDirectory(appSettings.newWindowUsesLastDirectory)
        openWindow(savedProfile, directory)
    }

    // Also called from the dock and single-instance handler, which have no window owner.
    function createWindow() {
        createWindowFrom(lastTerminalWindow)
    }

    function createWindowFrom(sourceWindow, savedProfile = null) {
        var profile = savedProfile ?? (appSettings.newWindowUsesLastProfile ? appSettings.lastUsedProfile() : null)
        var useLastDirectory = appSettings.newWindowUsesLastDirectory
        var sourceDirectory = useLastDirectory && sourceWindow ? sourceWindow.currentWorkingDirectory() : ""
        openWindow(profile, appSettings.launchDirectory(useLastDirectory, sourceDirectory))
    }

    function openWindow(savedProfile, directory) {
        var window = windowComponent.createObject(null, {
            initialProfile: savedProfile,
            initialWorkingDirectory: directory
        })
        if (!window)
            return

        windowsModel.append({ window: window })
        window.show()
        window.requestActivate()
    }

    function closeWindow(window) {
        if (window === lastTerminalWindow || windowsModel.count === 1) {
            if (appSettings.newWindowUsesLastDirectory || appSettings.newTabUsesLastDirectory)
                appSettings.rememberWorkingDirectory(window.currentWorkingDirectory())
            lastTerminalWindow = null
        }
        for (var i = 0; i < windowsModel.count; i++) {
            if (windowsModel.get(i).window === window) {
                windowsModel.remove(i)
                break
            }
        }

        window.destroy()

        if (windowsModel.count === 0) {
            appSettings.close()
        }
    }
}
