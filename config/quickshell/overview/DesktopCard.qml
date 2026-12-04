// A desktop in the strip: mini wallpaper + its windows. Click = go there, hover x = remove, drop a window = move it here.
import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland

Item {
    id: card
    required property int num
    required property int wsId
    required property var win
    readonly property var ov: win.ov
    readonly property var c: win.c
    readonly property bool active: win.activeId === wsId
    readonly property real s: win.cardW / Math.max(1, win.width)

    width: win.cardW
    height: win.cardH + 26
    scale: tap.pressed ? 0.96 : drop.containsDrag ? 1.07 : hover.hovered ? 1.03 : 1
    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }

    ClippingRectangle {
        id: frame
        width: win.cardW
        height: win.cardH
        radius: 12
        color: card.c.surface_container
        border.width: card.active || drop.containsDrag ? 3 : 1
        border.color: drop.containsDrag ? card.c.tertiary : card.active ? card.c.primary : Qt.alpha(card.c.outline, 0.5)

        Image {
            anchors.fill: parent
            source: card.ov.wallpaper
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(card.win.cardW * 2, card.win.cardH * 2)
            asynchronous: true
        }
        Repeater {
            model: card.win.windowsOn(card.wsId)
            Item {
                id: mini
                required property var modelData
                readonly property var g: card.win.geom(modelData)
                x: g.x * card.s; y: g.y * card.s
                width: g.w * card.s; height: g.h * card.s
                ScreencopyView {
                    id: cap
                    anchors.fill: parent
                    captureSource: card.ov.open ? mini.modelData.wayland : null
                    live: false
                    Connections {
                        target: card.ov
                        function onOpenSerialChanged() { if (card.ov.open) cap.captureFrame() }
                    }
                }
                // fallback while there's no frame yet
                Rectangle {
                    anchors.fill: parent
                    visible: !cap.hasContent
                    radius: 3
                    color: Qt.alpha(card.c.surface_container_high, 0.9)
                    border.width: 1
                    border.color: Qt.alpha(card.c.primary, 0.4)
                }
            }
        }
    }

    // remove (hover, like macOS)
    Rectangle {
        visible: hover.hovered && card.ov.spaces > 1
        x: -9; y: -9
        width: 24; height: 24; radius: 12
        color: xHover.hovered ? card.c.error : card.c.surface_container_high
        border.width: 1
        border.color: Qt.alpha(card.c.outline, 0.6)
        z: 2
        Text {
            anchors.centerIn: parent
            text: "󰅖"
            color: xHover.hovered ? card.c.surface : card.c.on_surface
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 13
        }
        HoverHandler { id: xHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: card.ov.removeSpace(card.num) }
    }

    Text {
        anchors.horizontalCenter: frame.horizontalCenter
        anchors.top: frame.bottom
        anchors.topMargin: 7
        text: "Desktop " + card.num
        color: card.active ? card.c.on_surface : card.c.on_surface_variant
        font.family: "JetBrainsMono Nerd Font"
        font.pixelSize: 13
        font.weight: card.active ? Font.Bold : Font.Normal
    }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    // click = slide to it (stay in the overview), double-click = go there and close
    TapHandler {
        id: tap
        onTapped: (ev, button) => { if (!xHover.hovered && tapCount === 1) card.ov.gotoWorkspace(card.wsId, false) }
        onDoubleTapped: if (!xHover.hovered) card.ov.gotoWorkspace(card.wsId, true)
    }
    DropArea {
        id: drop
        anchors.fill: frame
        keys: ["hypr-window"]
        onDropped: drop => { card.ov.moveWindow(drop.source.address, card.wsId); drop.accept() }
    }
}
