// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick.Controls

GroupBox {
    id: group
    required property TerminalProfile terminalProfile
    required property string caption
    required property real panelWidth

    title: scope.fittedText

    ProfileScopeText {
        id: scope
        terminalProfile: group.terminalProfile
        caption: group.caption
        font: group.label?.font ?? group.font
        widthBudget: group.panelWidth - group.leftPadding - group.rightPadding
    }
}
