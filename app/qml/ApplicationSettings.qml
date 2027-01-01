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

QtObject {
    readonly property string version: appVersion
    readonly property int profileVersion: 2

    // STATIC CONSTANTS ////////////////////////////////////////////////////////
    readonly property real screenCurvatureSize: 0.6
    readonly property real minimumFontScaling: 0.25
    readonly property real maximumFontScaling: 2.50

    readonly property int defaultMargin: 16

    readonly property real minBurnInFadeTime: 0.16
    readonly property real maxBurnInFadeTime: 1.6

    property bool isMacOS: Qt.platform.os === "osx"

    // GENERAL SETTINGS ///////////////////////////////////////////////////////
    property bool showMenubar: false
    readonly property int maximumProfileMenuLimit: 50
    property int profileMenuLimit: 20
    property var recentProfileIds: []
    property int nextCustomProfileId: 1
    property var builtinProfileFontScales: ({})
    property bool newWindowUsesLastProfile: false
    property bool newWindowUsesLastDirectory: false
    property bool newTabUsesLastProfile: false
    property bool newTabUsesLastDirectory: false
    property string lastWorkingDirectory: ""

    property bool showTerminalSize: true
    property real windowScaling: 1.0

    property int effectsFrameSkip: 3
    property bool verbose: false

    property real bloomQuality: 0.5
    property real burnInQuality: 0.5

    property bool useCustomCommand: false
    property string customCommand: ""
    property real fontScaling: 1.0
    property bool defaultLocalSelectionMode: true
    property bool localScrollbackOnly: false
    property bool copyOnSelect: false
    property int osc52MaxKiB: 1024
    property string localSelectionShortcut: isMacOS ? "Meta+Shift+M" : "Ctrl+Shift+M"

    // Default launches copy this profile; session zoom never mutates it.
    readonly property TerminalProfile defaultProfile: TerminalProfile {}

    signal initializedSettings(bool profileFromCommandLine)

    function close() {
        storeSettings()
        storeCustomProfiles()
        Qt.quit()
    }

    property Storage storage: Storage {}

    function stringify(obj) {
        var replacer = function (key, val) {
            return key !== "profileFontScale" && typeof val === "number" ? Number(val.toFixed(4)) : val
        }
        return JSON.stringify(obj, replacer, 2)
    }

    function composeSettingsString() {
        var settings = {
            "effectsFrameSkip": effectsFrameSkip,
            "windowScaling": windowScaling,
            "showTerminalSize": showTerminalSize,
            "fontScaling": fontScaling,
            // Null records an intentionally independent default, not a legacy missing link.
            "defaultProfileId": defaultProfile.savedProfileId || null,
            "showMenubar": showMenubar,
            "profileMenuLimit": profileMenuLimit,
            "recentProfileIds": recentProfileIds,
            "newWindowUsesLastProfile": newWindowUsesLastProfile,
            "newWindowUsesLastDirectory": newWindowUsesLastDirectory,
            "newTabUsesLastProfile": newTabUsesLastProfile,
            "newTabUsesLastDirectory": newTabUsesLastDirectory,
            "lastWorkingDirectory": newWindowUsesLastDirectory || newTabUsesLastDirectory ? lastWorkingDirectory : "",
            "bloomQuality": bloomQuality,
            "burnInQuality": burnInQuality,
            "useCustomCommand": useCustomCommand,
            "customCommand": customCommand,
            "defaultLocalSelectionMode": defaultLocalSelectionMode,
            "localScrollbackOnly": localScrollbackOnly,
            "copyOnSelect": copyOnSelect,
            "osc52MaxKiB": osc52MaxKiB,
            "localSelectionShortcut": localSelectionShortcut
        }
        return stringify(settings)
    }

    function loadSettings() {
        var settingsString = storage.getSetting("_CURRENT_SETTINGS")
        var profileString = storage.getSetting("_CURRENT_PROFILE")

        if (!settingsString)
            return
        if (!profileString)
            return

        var settings = loadSettingsString(settingsString)
        defaultProfile.applyString(profileString)
        restoreDefaultProfileSource(settings.defaultProfileId)

        if (verbose)
            console.log("Loading settings: " + settingsString + profileString)
    }

    function storeSettings() {
        var settingsString = composeSettingsString()
        var profileString = stringify(defaultProfileSnapshot())

        storage.setSetting("_CURRENT_SETTINGS", settingsString)
        storage.setSetting("_CURRENT_PROFILE", profileString)

        if (verbose) {
            console.log("Storing settings: " + settingsString)
            console.log("Storing profile: " + profileString)
        }
    }

    function loadSettingsString(settingsString) {
        var settings = JSON.parse(settingsString)

        showTerminalSize = settings.showTerminalSize
                !== undefined ? settings.showTerminalSize : showTerminalSize

        effectsFrameSkip = settings.effectsFrameSkip !== undefined ? settings.effectsFrameSkip : effectsFrameSkip
        windowScaling = settings.windowScaling
                !== undefined ? settings.windowScaling : windowScaling

        fontScaling = settings.fontScaling !== undefined ? settings.fontScaling : fontScaling
        defaultProfile.savedProfileId = settings.defaultProfileId ?? ""

        showMenubar = settings.showMenubar !== undefined ? settings.showMenubar : showMenubar
        if (Number.isInteger(settings.profileMenuLimit))
            profileMenuLimit = Math.max(1, Math.min(maximumProfileMenuLimit, settings.profileMenuLimit))
        if (Array.isArray(settings.recentProfileIds))
            recentProfileIds = settings.recentProfileIds.filter(id => typeof id === "string")
        newWindowUsesLastProfile = settings.newWindowUsesLastProfile === true
        newWindowUsesLastDirectory = settings.newWindowUsesLastDirectory === true
        newTabUsesLastProfile = settings.newTabUsesLastProfile === true
        newTabUsesLastDirectory = settings.newTabUsesLastDirectory === true
        lastWorkingDirectory = typeof settings.lastWorkingDirectory === "string" ? settings.lastWorkingDirectory : ""

        bloomQuality = settings.bloomQuality !== undefined ? settings.bloomQuality : bloomQuality
        burnInQuality = settings.burnInQuality
                !== undefined ? settings.burnInQuality : burnInQuality

        useCustomCommand = settings.useCustomCommand
                !== undefined ? settings.useCustomCommand : useCustomCommand
        customCommand = settings.customCommand
                !== undefined ? settings.customCommand : customCommand

        defaultLocalSelectionMode = settings.defaultLocalSelectionMode ?? defaultLocalSelectionMode
        localScrollbackOnly = settings.localScrollbackOnly ?? localScrollbackOnly
        copyOnSelect = settings.copyOnSelect ?? copyOnSelect
        osc52MaxKiB = Math.min(16384, Math.max(1, settings.osc52MaxKiB ?? osc52MaxKiB))
        localSelectionShortcut = settings.localSelectionShortcut ?? localSelectionShortcut
        return settings
    }

    function storeCustomProfiles() {
        storage.setSetting("_CUSTOM_PROFILES", composeCustomProfilesString())
    }

    function loadCustomProfiles() {
        var customProfileString = storage.getSetting("_CUSTOM_PROFILES")
        if (customProfileString === undefined)
            customProfileString = "[]"
        loadCustomProfilesString(customProfileString)
    }

    function loadCustomProfilesString(customProfilesString) {
        var customProfiles = JSON.parse(customProfilesString)
        // Reserve existing IDs before assigning any to profiles saved by older versions.
        for (var saved of customProfiles) {
            if (Number.isInteger(saved.customId))
                nextCustomProfileId = Math.max(nextCustomProfileId, saved.customId + 1)
        }
        for (var i = 0; i < customProfiles.length; i++) {
            var profile = customProfiles[i]

            if (verbose)
                console.log("Loading custom profile: " + stringify(profile))

            appendCustomProfile(profile.text, profile.obj_string, profile.customId)
        }
    }

    function composeCustomProfilesString() {
        var customProfiles = []
        for (var i = 0; i < profilesList.count; i++) {
            var profile = profilesList.get(i)
            if (profile.builtin)
                continue
            customProfiles.push({
                                    "text": profile.text,
                                    "obj_string": profile.obj_string,
                                    "builtin": false,
                                    "customId": profile.customId
                                })
        }
        return stringify(customProfiles)
    }

    function appendCustomProfile(name, profileString, customId) {
        if (!Number.isInteger(customId))
            customId = nextCustomProfileId++
        profilesList.append({
                                "text": name,
                                "obj_string": profileString,
                                "builtin": false,
                                "customId": customId
                            })
    }

    function removeCustomProfile(index) {
        if (index < 0 || index >= profilesList.count || profilesList.get(index).builtin)
            return
        var id = profileIdAt(index)
        if (defaultProfile.savedProfileId === id) {
            defaultProfile.profileFontScale = defaultProfileSnapshot().profileFontScale
            defaultProfile.savedProfileId = ""
        }
        profilesList.remove(index)
        recentProfileIds = recentProfileIds.filter(recentId => recentId !== id)
    }

    function profileIdAt(index) {
        var profile = profilesList.get(index)
        return profile.builtin ? "builtin:" + (profile.legacyName || profile.text) : "custom:" + profile.customId
    }

    function profileSettingsAt(index) {
        var entry = profilesList.get(index)
        var scale = entry.builtin ? builtinProfileFontScales[profileIdAt(index)] : undefined
        if (scale === undefined)
            return entry.obj_string
        var settings = JSON.parse(entry.obj_string)
        settings.profileFontScale = scale
        return JSON.stringify(settings)
    }

    // These copies survive ListModel changes and keep duplicate names independently selectable.
    readonly property var savedProfiles: {
        var entries = []
        for (var i = 0; i < profilesList.count; ++i) {
            var profile = profilesList.get(i)
            entries.push({ id: profileIdAt(i), name: profile.text, settings: profileSettingsAt(i) })
        }
        return entries
    }

    readonly property var launchProfiles: {
        var remaining = new Map(savedProfiles.map(profile => [profile.id, profile]))
        var ordered = []
        for (var id of recentProfileIds) {
            if (remaining.has(id)) {
                ordered.push(remaining.get(id))
                remaining.delete(id)
            }
        }
        // Unused profiles fill spare slots in library order, including on first run.
        return ordered.concat(Array.from(remaining.values())).slice(0, profileMenuLimit)
    }

    function lastUsedProfile() {
        for (var id of recentProfileIds) {
            var saved = savedProfiles.find(profile => profile.id === id)
            if (saved)
                return saved
        }
        return null
    }

    function rememberWorkingDirectory(path) {
        if ((newWindowUsesLastDirectory || newTabUsesLastDirectory) && path && fileIO.isReadableDirectory(path))
            lastWorkingDirectory = path
    }

    function launchDirectory(useLast, sourceDirectory = "") {
        if (useLast) {
            rememberWorkingDirectory(sourceDirectory)
            if (lastWorkingDirectory && fileIO.isReadableDirectory(lastWorkingDirectory))
                return lastWorkingDirectory
        }
        return workdir
    }

    function recordProfileUse(id) {
        if (recentProfileIds[0] !== id)
            recentProfileIds = [id].concat(recentProfileIds.filter(recentId => recentId !== id))
    }

    function loadSavedProfile(index, target) {
        if (!target || index < 0 || index >= profilesList.count)
            return
        applySavedProfile(savedProfiles[index], target)
    }

    function applySavedProfile(savedProfile, target) {
        target.applyString(savedProfile.settings)
        target.savedProfileId = savedProfile.id
        if (target !== defaultProfile)
            recordProfileUse(savedProfile.id)
    }

    function defaultProfileSnapshot() {
        var settings = defaultProfile.snapshot()
        var saved = savedProfiles.find(entry => entry.id === defaultProfile.savedProfileId)
        if (saved)
            settings.profileFontScale = JSON.parse(saved.settings).profileFontScale ?? 1.0
        return settings
    }

    function restoreDefaultProfileSource(storedId) {
        if (storedId === null)
            return
        if (defaultProfile.savedProfileId) {
            if (!savedProfiles.some(entry => entry.id === defaultProfile.savedProfileId))
                defaultProfile.savedProfileId = ""
            return
        }

        // Older versions stored only a copy of the default's appearance, without a library ID.
        // Link it only when one saved profile matches; duplicate matches must stay independent.
        var snapshot = defaultProfile.snapshot()
        var matches = savedProfiles.filter(entry => {
            var settings = JSON.parse(entry.settings)
            // A sparse imported profile isn't enough evidence to identify the source.
            return ["fontName", "fontSource", "fontColor", "backgroundColor", "rasterization"]
                    .every(key => settings[key] !== undefined) &&
                    Object.keys(settings).every(key => key === "profileFontScale" ||
                        !(key in snapshot) || settings[key] === snapshot[key])
        })
        if (matches.length !== 1)
            return

        var saved = matches[0]
        defaultProfile.savedProfileId = saved.id
        // A size already saved to the named profile takes precedence over the legacy copy.
        if (JSON.parse(saved.settings).profileFontScale === undefined && snapshot.profileFontScale !== 1.0)
            storeSavedProfileFontScale(savedProfiles.indexOf(saved), snapshot.profileFontScale)
    }

    function storeSavedProfileFontScale(index, scale) {
        var entry = profilesList.get(index)
        if (entry.builtin) {
            // Keep the built-in preset intact; persist only the user's size override.
            var id = profileIdAt(index)
            builtinProfileFontScales = Object.assign({}, builtinProfileFontScales, { [id]: scale })
            storage.setSetting("_BUILTIN_PROFILE_FONT_SCALES", JSON.stringify(builtinProfileFontScales))
        } else {
            var settings = JSON.parse(entry.obj_string)
            settings.profileFontScale = scale
            profilesList.setProperty(index, "obj_string", JSON.stringify(settings))
            storeCustomProfiles()
        }
    }

    function saveProfileFontSize(profile) {
        var scale = profile.fontScaling / fontScaling
        var id = profile.savedProfileId
        if (!id) {
            if (defaultProfile.savedProfileId)
                return false
            defaultProfile.profileFontScale = scale
            storeSettings()
        } else {
            var index = savedProfiles.findIndex(entry => entry.id === id)
            if (index < 0)
                return false
            storeSavedProfileFontScale(index, scale)
        }
        profile.profileFontScale = scale
        profile.fontZoomOffset = 0
        return true
    }

    // PROFILES ///////////////////////////////////////////////////////////////
    property ListModel profilesList: ListModel {
        ListElement {
            text: "Default Amber"
            obj_string: '{
                "ambientLight": 0.3,
                "backgroundColor": "#000000",
                "bloom": 0.6,
                "brightness": 0.5,
                "burnIn": 0.3,
                "chromaColor": 0.2,
                "contrast": 0.8,
                "flickering": 0.1,
                "fontColor": "#ff8100",
                "fontName": "TERMINESS_SCALED",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.2,
                "horizontalSync": 0.1,
                "jitter": 0.2,
                "rasterization": 0,
                "rgbShift": 0,
                "saturationColor": 0.2,
                "screenCurvature": 0.2,
                "screenRadius": 0.1,
                "staticNoise": 0.1,
                "windowOpacity": 1,
                "margin": 0.3,
                "blinkingCursor": false,
                "frameSize": 0.1,
                "frameColor": "#cfcfcf",
                "frameShininess": 0.3
            }'
            builtin: true
        }
        ListElement {
            text: "Monochrome Green"
            obj_string: '{
                "ambientLight": 0.3,
                "backgroundColor": "#000000",
                "bloom": 0.5,
                "brightness": 0.5,
                "burnIn": 0.3,
                "chromaColor": 0.0,
                "contrast": 0.8,
                "flickering": 0.1,
                "fontColor": "#0ccc68",
                "fontName": "DEPARTURE_MONO_SCALED",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.2,
                "horizontalSync": 0.1,
                "jitter": 0.2,
                "rasterization": 0,
                "rgbShift": 0,
                "saturationColor": 0.0,
                "screenCurvature": 0.3,
                "screenRadius": 0.2,
                "staticNoise": 0.1,
                "windowOpacity": 1,
                "margin": 0.3,
                "blinkingCursor": false,
                "frameSize": 0.1,
                "frameColor": "#d4d4d4",
                "frameShininess": 0.1
            }'
            builtin: true
        }
        ListElement {
            text: "Deep Blue"
            obj_string: '{
                "ambientLight": 0.0,
                "backgroundColor": "#000000",
                "bloom": 0.6,
                "brightness": 0.5,
                "burnIn": 0.3,
                "chromaColor": 1.0,
                "contrast": 0.8,
                "flickering": 0.1,
                "fontColor": "#7fb4ff",
                "fontName": "BIGBLUE_TERMINAL_SCALED",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.2,
                "horizontalSync": 0.1,
                "jitter": 0.2,
                "rasterization": 0,
                "rgbShift": 0,
                "saturationColor": 0.2,
                "screenCurvature": 0.4,
                "screenRadius": 0.1,
                "staticNoise": 0.1,
                "windowOpacity": 1,
                "margin": 0.3,
                "blinkingCursor": false,
                "frameSize": 0.1,
                "frameColor": "#ffffff",
                "frameShininess": 0.9
            }'
            builtin: true
        }
        ListElement {
            text: "Commodore 64"
            obj_string: '{
                "ambientLight": 0.4,
                "backgroundColor": "#3b3b8f",
                "bloom": 0.4,
                "brightness": 0.6,
                "burnIn": 0.1,
                "chromaColor": 0.0,
                "contrast": 0.7,
                "flickering": 0.1,
                "fontColor": "#a9a7ff",
                "fontName": "COMMODORE_64_SCALED",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.1,
                "horizontalSync": 0.0,
                "jitter": 0.0,
                "rasterization": 1,
                "rgbShift": 0,
                "saturationColor": 0,
                "screenCurvature": 0.5,
                "screenRadius": 0.1,
                "staticNoise": 0.1,
                "windowOpacity": 1,
                "margin": 0.3,
                "blinkingCursor": false,
                "frameSize": 0.5,
                "frameColor": "#999999",
                "frameShininess": 0.0
            }'
            builtin: true
        }
        ListElement {
            text: "Commodore PET"
            obj_string: '{
                "ambientLight": 0.0,
                "backgroundColor": "#000000",
                "bloom": 0.4,
                "brightness": 0.5,
                "burnIn": 0.4,
                "chromaColor": 0,
                "contrast": 0.8,
                "flickering": 0.2,
                "fontColor": "#ffffff",
                "fontName": "COMMODORE_PET_SCALED",
                "fontSource": 0,
                "fontWidth": 1.25,
                "lineSpacing": 0.1,
                "glowingLine": 0.3,
                "horizontalSync": 0.2,
                "jitter": 0.15,
                "rasterization": 1,
                "rgbShift": 0.0,
                "saturationColor": 0,
                "screenCurvature": 0.7,
                "screenRadius": 0.3,
                "staticNoise": 0.2,
                "windowOpacity": 1,
                "margin": 0.2,
                "blinkingCursor": false,
                "frameSize": 0.5,
                "frameColor": "#000000",
                "frameShininess": 0.6
            }'
            builtin: true
        }
        ListElement {
            text: "Apple ]["
            obj_string: '{
                "ambientLight": 1.0,
                "backgroundColor": "#001100",
                "bloom": 0.3,
                "brightness": 0.5,
                "burnIn": 0.3,
                "chromaColor": 0,
                "contrast": 0.8,
                "flickering": 0.2,
                "fontColor": "#4dff6b",
                "fontName": "APPLE_II_SCALED",
                "fontSource": 0,
                "fontWidth": 1.25,
                "lineSpacing": 0.1,
                "glowingLine": 0.3,
                "horizontalSync": 0.2,
                "jitter": 0.2,
                "rasterization": 1,
                "rgbShift": 0.0,
                "saturationColor": 0,
                "screenCurvature": 0.5,
                "screenRadius": 0.3,
                "staticNoise": 0.2,
                "windowOpacity": 1,
                "margin": 0.0,
                "blinkingCursor": false,
                "frameSize": 0.2,
                "frameColor": "#ffffff",
                "frameShininess": 0.8
            }'
            builtin: true
        }
        ListElement {
            text: "Atari 400"
            obj_string: '{
                "ambientLight": 0.1,
                "backgroundColor": "#0f1f5a",
                "bloom": 0.1,
                "brightness": 0.6,
                "burnIn": 0.2,
                "chromaColor": 0,
                "contrast": 0.9,
                "flickering": 0.1,
                "fontColor": "#8ed6ff",
                "fontName": "ATARI_400_SCALED",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.1,
                "horizontalSync": 0.0,
                "jitter": 0.0,
                "rasterization": 1,
                "rgbShift": 0.0,
                "saturationColor": 0,
                "screenCurvature": 0.4,
                "screenRadius": 0.2,
                "staticNoise": 0.1,
                "windowOpacity": 1,
                "margin": 0.2,
                "blinkingCursor": false,
                "frameSize": 0.4,
                "frameColor": "#cccccc",
                "frameShininess": 0.3
            }'
            builtin: true
        }
        ListElement {
            text: "IBM VGA 8x16"
            obj_string: '{
                "ambientLight": 0.2,
                "backgroundColor": "#000000",
                "bloom": 0.2,
                "brightness": 0.6,
                "burnIn": 0.1,
                "chromaColor": 0.5,
                "contrast": 1.0,
                "flickering": 0.1,
                "fontColor": "#c0c0c0",
                "fontName": "IBM_VGA_8x16",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.1,
                "horizontalSync": 0.0,
                "jitter": 0.0,
                "rasterization": 1,
                "rgbShift": 0.1,
                "saturationColor": 0,
                "screenCurvature": 0.3,
                "screenRadius": 0.1,
                "staticNoise": 0.0,
                "windowOpacity": 1,
                "margin": 0.2,
                "blinkingCursor": false,
                "frameSize": 0.1,
                "frameColor": "#ffffff",
                "frameShininess": 0.3
            }'
            builtin: true
        }
        ListElement {
            text: "IBM 3278 Reborn"
            obj_string: '{
                "ambientLight": 0.2,
                "backgroundColor": "#000000",
                "bloom": 0.2,
                "brightness": 0.5,
                "burnIn": 0.5,
                "chromaColor": 0,
                "contrast": 0.8,
                "flickering": 0,
                "fontColor": "#3cff7a",
                "fontName": "IBM_3278",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.0,
                "horizontalSync": 0,
                "jitter": 0,
                "rasterization": 4,
                "rgbShift": 0,
                "saturationColor": 0,
                "screenCurvature": 0,
                "screenRadius": 0.0,
                "staticNoise": 0.0,
                "windowOpacity": 1,
                "margin": 0.1,
                "blinkingCursor": false,
                "frameSize": 0,
                "frameColor": "#ffffff",
                "frameShininess": 0.2
            }'
            builtin: true
        }
        ListElement {
            text: "Neon Cyan"
            obj_string: '{
                "ambientLight": 0.1,
                "backgroundColor": "#001018",
                "bloom": 0.6,
                "brightness": 0.6,
                "burnIn": 0.1,
                "chromaColor": 1,
                "contrast": 0.9,
                "flickering": 0.1,
                "fontColor": "#52f7ff",
                "fontName": "IOSEVKA",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.2,
                "horizontalSync": 0.0,
                "jitter": 0.1,
                "rasterization": 4,
                "rgbShift": 0.0,
                "saturationColor": 0.6,
                "screenCurvature": 0,
                "screenRadius": 0.0,
                "staticNoise": 0.1,
                "windowOpacity": 0.8,
                "margin": 0.1,
                "blinkingCursor": false,
                "frameSize": 0,
                "frameColor": "#c3c3c3",
                "frameShininess": 0.2
            }'
            builtin: true
        }
        ListElement {
            text: "Ghost Terminal"
            obj_string: '{
                "ambientLight": 0.3,
                "backgroundColor": "#0b1014",
                "bloom": 0.3,
                "brightness": 0.6,
                "burnIn": 0.2,
                "chromaColor": 0,
                "contrast": 0.5,
                "flickering": 0.0,
                "fontColor": "#a6b3c0",
                "fontName": "JETBRAINS_MONO",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.1,
                "horizontalSync": 0.0,
                "jitter": 0.0,
                "rasterization": 4,
                "rgbShift": 0.0,
                "saturationColor": 0.0,
                "screenCurvature": 0,
                "screenRadius": 0.0,
                "staticNoise": 0.1,
                "windowOpacity": 0.7,
                "margin": 0.1,
                "blinkingCursor": false,
                "frameSize": 0,
                "frameColor": "#a7a7a7",
                "frameShininess": 0.2
            }'
            builtin: true
        }
        ListElement {
            text: "Plasma"
            obj_string: '{
                "ambientLight": 0.1,
                "backgroundColor": "#070014",
                "bloom": 0.7,
                "brightness": 0.6,
                "burnIn": 0.1,
                "chromaColor": 1,
                "contrast": 0.8,
                "flickering": 0.1,
                "fontColor": "#ff9bd6",
                "fontName": "FIRA_CODE",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.2,
                "horizontalSync": 0.0,
                "jitter": 0.1,
                "rasterization": 4,
                "rgbShift": 0.1,
                "saturationColor": 0.8,
                "screenCurvature": 0,
                "screenRadius": 0.0,
                "staticNoise": 0.1,
                "windowOpacity": 1.0,
                "margin": 0.1,
                "blinkingCursor": false,
                "frameSize": 0,
                "frameColor": "#d0d0d0",
                "frameShininess": 0.2
            }'
            builtin: true
        }
        ListElement {
            text: "Boring"
            obj_string: '{
                "ambientLight": 0.1,
                "backgroundColor": "#000000",
                "bloom": 0.5,
                "brightness": 0.5,
                "burnIn": 0.05,
                "chromaColor": 1,
                "contrast": 0.8,
                "flickering": 0.0,
                "fontColor": "#ffffff",
                "fontName": "JETBRAINS_MONO",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.1,
                "horizontalSync": 0,
                "jitter": 0.0,
                "rasterization": 4,
                "rgbShift": 0,
                "saturationColor": 0.0,
                "screenCurvature": 0,
                "screenRadius": 0.0,
                "staticNoise": 0.0,
                "windowOpacity": 1.0,
                "margin": 0.0,
                "blinkingCursor": false,
                "frameSize": 0,
                "frameColor": "#c0c0c0",
                "frameShininess": 0.2
            }'
            builtin: true
        }
        ListElement {
            text: "E-Ink"
            obj_string: '{
                "ambientLight": 0.6,
                "backgroundColor": "#f2f2ec",
                "bloom": 0.0,
                "brightness": 1.0,
                "burnIn": 0.6,
                "chromaColor": 0,
                "contrast": 0.5,
                "flickering": 0.0,
                "fontColor": "#101010",
                "fontName": "HACK",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.0,
                "horizontalSync": 0.0,
                "jitter": 0.0,
                "rasterization": 4,
                "rgbShift": 0,
                "saturationColor": 0,
                "screenCurvature": 0,
                "screenRadius": 0.0,
                "staticNoise": 0.0,
                "windowOpacity": 1,
                "margin": 0.1,
                "blinkingCursor": false,
                "frameSize": 0,
                "frameColor": "#cdcdcd",
                "frameShininess": 0.2
            }'
            builtin: true
        }
    }

    function appendModernProfile(name, legacyName, foreground, background) {
        // Supply the whole profile so loading it never inherits a CRT effect.
        var profile = {
            "ambientLight": 0,
            "backgroundColor": background,
            "bloom": 0,
            "brightness": 0.5,
            "burnIn": 0,
            "chromaColor": 0,
            "preserveTerminalColors": true,
            "contrast": 1,
            "flickering": 0,
            "fontColor": foreground,
            "fontName": "JETBRAINS_MONO",
            "fontSource": defaultProfile.bundled_fonts,
            "fontWidth": 1,
            "lineSpacing": 0.1,
            "glowingLine": 0,
            "horizontalSync": 0,
            "jitter": 0,
            "rasterization": defaultProfile.modern_rasterization,
            "rgbShift": 0,
            "saturationColor": 0,
            "screenCurvature": 0,
            "screenRadius": 0,
            "staticNoise": 0,
            "windowOpacity": 1,
            "margin": 0.15,
            "blinkingCursor": false,
            "frameSize": 0,
            "frameColor": "#ffffff",
            "frameShininess": 0
        }
        // The original name is the saved ID suffix; changing the display name must not reset preferences.
        profilesList.append({"text": name, "legacyName": legacyName, "obj_string": stringify(profile), "builtin": true})
    }

    function loadModernProfiles() {
        // Foreground/background adaptations, not ANSI palette imports.
        appendModernProfile("Basico", "Terminal.app Basic", "#17324d", "#f4f8fc")
        appendModernProfile("Grassy", "Terminal.app Grass", "#fff0a5", "#13773d")
        appendModernProfile("Homegrown", "Terminal.app Homebrew", "#00ff80", "#071a0c")
        appendModernProfile("Novelty", "Terminal.app Novel", "#56323c", "#f0dfb0")
        appendModernProfile("Oceanic", "Terminal.app Ocean", "#d8f4ff", "#123b82")
        appendModernProfile("Pro Mode", "Terminal.app Pro", "#e8e0ff", "#160d2b")

        appendModernProfile("Dark", "GNOME Dark", "#d8c7ff", "#171421")
        appendModernProfile("Light", "GNOME Light", "#39285e", "#fff8e8")
        appendModernProfile("Solarized Dark", "GNOME Solarized Dark", "#93d7c8", "#002b36")
        appendModernProfile("Solarized Light", "GNOME Solarized Light", "#496f79", "#fff3d1")
        appendModernProfile("Tango Dark", "GNOME Tango Dark", "#f3b6a8", "#292b3d")
        appendModernProfile("Ubuntu", "GNOME Ubuntu", "#ffd6ec", "#300a24")
    }

    function getProfileIndexByName(name) {
        var legacyIndex = -1
        for (var i = 0; i < profilesList.count; i++) {
            var entry = profilesList.get(i)
            if (entry.text === name)
                return i
            if (entry.builtin && entry.legacyName && entry.legacyName === name)
                legacyIndex = i
        }
        return legacyIndex
    }

    Component.onCompleted: {
        // Manage the arguments from the QML side.
        var args = Qt.application.arguments
        if (args.indexOf("--verbose") !== -1) {
            verbose = true
        }
        loadModernProfiles()
        loadCustomProfiles()
        builtinProfileFontScales = JSON.parse(storage.getSetting("_BUILTIN_PROFILE_FONT_SCALES") ?? "{}")
        if (args.indexOf("--default-settings") === -1)
            loadSettings()

        var profileFromCommandLine = false
        var profileArgPosition = args.indexOf("--profile")
        if (profileArgPosition === -1)
            profileArgPosition = args.indexOf("-p")
        if (profileArgPosition !== -1) {
            var profileIndex = getProfileIndexByName(args[profileArgPosition + 1])
            if (profileIndex !== -1) {
                loadSavedProfile(profileIndex, defaultProfile)
                recordProfileUse(profileIdAt(profileIndex))
                profileFromCommandLine = true
            } else {
                console.log("Warning: selected profile is not valid; ignoring it")
            }
        }

        initializedSettings(profileFromCommandLine)
    }

    // VARS ///////////////////////////////////////////////////////////////////
    property Label _sampleLabel: Label {
        text: "100%"
    }
    property real labelWidth: _sampleLabel.width
}
