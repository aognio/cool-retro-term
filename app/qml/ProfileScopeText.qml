// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

FontMetrics {
    required property TerminalProfile terminalProfile
    required property string caption
    required property real widthBudget

    readonly property string profileName: appSettings.savedProfiles
        .find(profile => profile.id === terminalProfile.savedProfileId)?.name ?? ""
    readonly property string fittedText: {
        // Titles are single-line, and names must not be interpreted as rich text.
        if (profileName && !/[<\r\n]/.test(profileName)) {
            var named = qsTr("%1 (Applies to “%2”, the selected profile)").arg(caption).arg(profileName)
            if (advanceWidth(named) <= widthBudget)
                return named
        }
        return qsTr("%1 (Applies to the selected profile)").arg(caption)
    }
}
