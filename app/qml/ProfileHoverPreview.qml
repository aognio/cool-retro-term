// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Window

Item {
    id: hoverPreview
    required property ListView list
    required property Item overlayParent
    required property var profileAt

    anchors.fill: parent
    z: 1
    readonly property bool previewLoaded: card.active
    property bool showing: false
    property point lastPosition: Qt.point(-1, -1)
    property point anchorPosition: Qt.point(0, 0)
    property string previewSettings: ""

    function indexAtPointer() {
        const position = list.contentItem.mapFromItem(hoverPreview, lastPosition.x, lastPosition.y)
        return list.indexAt(position.x, position.y)
    }

    function dismiss() {
        delay.stop()
        showing = false
        lastPosition = Qt.point(-1, -1)
    }

    function trackPointer() {
        if (!hover.hovered || !visible || !Window.window?.active || list.moving) {
            dismiss()
            return
        }
        const position = hover.point.position
        if (lastPosition.x === position.x && lastPosition.y === position.y)
            return
        dismiss()
        lastPosition = position
        if (indexAtPointer() >= 0)
            delay.start()
    }

    HoverHandler {
        id: hover
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onPointChanged: hoverPreview.trackPointer()
        onHoveredChanged: hoverPreview.trackPointer()
    }

    Connections {
        target: hoverPreview.list
        function onContentXChanged() { hoverPreview.dismiss() }
        function onContentYChanged() { hoverPreview.dismiss() }
        function onModelChanged() { hoverPreview.dismiss() }
        function onCountChanged() { hoverPreview.dismiss() }
        function onWidthChanged() { hoverPreview.dismiss() }
    }
    Connections {
        target: hoverPreview.Window.window
        function onActiveChanged() { if (!target.active) hoverPreview.dismiss() }
    }
    onVisibleChanged: if (!visible) dismiss()

    Timer {
        id: delay
        interval: 3000
        onTriggered: {
            if (!hover.hovered || !hoverPreview.visible ||
                    !hoverPreview.Window.window?.active || hoverPreview.list.moving)
                return
            const index = hoverPreview.indexAtPointer()
            const saved = index >= 0 ? hoverPreview.profileAt(index) : null
            if (!saved)
                return
            hoverPreview.previewSettings = saved.settings
            hoverPreview.anchorPosition = hoverPreview.mapToItem(hoverPreview.overlayParent,
                hoverPreview.lastPosition.x, hoverPreview.lastPosition.y)
            hoverPreview.showing = true
        }
    }

    Loader {
        id: card
        parent: hoverPreview.overlayParent
        z: 10
        enabled: false // The preview is pass-through, even when it overlaps list rows.
        active: hoverPreview.showing || opacity > 0
        opacity: hoverPreview.showing ? 1 : 0
        Behavior on opacity {
            NumberAnimation { duration: 120; easing.type: Easing.OutQuad }
        }

        readonly property real margin: 8
        readonly property real gap: 16
        width: Math.max(1, Math.min(320, parent.width - 2 * margin, (parent.height - 2 * margin) * 1.6))
        height: width / 1.6
        x: Math.max(margin, Math.min(parent.width - width - margin,
                   hoverPreview.anchorPosition.x + width + gap + margin <= parent.width
                       ? hoverPreview.anchorPosition.x + gap : hoverPreview.anchorPosition.x - width - gap))
        y: Math.max(margin, Math.min(parent.height - height - margin, hoverPreview.anchorPosition.y + gap))

        sourceComponent: Rectangle {
            color: "#151515"
            border.color: "#777777"

            TerminalProfile {
                id: sampleProfile
                fontScaling: Math.max(appSettings.minimumFontScaling,
                    Math.min(appSettings.fontScaling * profileFontScale, appSettings.maximumFontScaling))
                Component.onCompleted: applyString(hoverPreview.previewSettings)
            }
            ProfilePreview {
                anchors.fill: parent
                anchors.margins: 1
                terminalProfile: sampleProfile
            }
        }
    }
}
