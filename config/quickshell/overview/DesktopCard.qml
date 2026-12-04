// A desktop in the strip: mini wallpaper + its windows.
// Click = go there, double-click = go there and close, hover x = remove,
// drag the card onto another card = swap the two desktops (reorder), drop a window on it = move the window here.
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
    readonly property Item frameItem: frame
    readonly property bool dragging: dragH.active

    // something droppable is over this card: a window from another desktop, or another desktop card of this strip
    readonly property bool dropHot: {
        const d = ov.dragData
        if (!d || dragging) return false
        const ok = ov.dragKind === "window" ? d.wsId !== wsId
                 : ov.dragKind === "desktop" ? d.num !== num && d.mon === (win.screen?.name ?? "")
                 : false
        return ok && win.hit(frame, ov.dragX, ov.dragY)
    }

    width: win.cardW
    height: win.cardH + 26
    z: dragging ? 10 : 0

    // the part that follows the pointer while the card is being dragged
    Item {
        id: body
        width: card.width
        height: card.height
        scale: card.dragging ? 1.06 : tap.pressed ? 0.96 : card.dropHot ? 1.07 : hover.hovered ? 1.03 : 1
        opacity: card.dragging ? 0.9 : 1
        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
        // spring back into the row after a drop (but follow the pointer 1:1 while dragging)
        Behavior on x { enabled: !card.dragging; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on y { enabled: !card.dragging; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        ClippingRectangle {
            id: frame
            width: card.win.cardW
            height: card.win.cardH
            radius: 12
            color: card.c.surface_container
            border.width: card.active || card.dropHot || card.dragging ? 3 : 1
            border.color: card.dropHot ? card.c.tertiary : card.active || card.dragging ? card.c.primary : Qt.alpha(card.c.outline, 0.5)

            Image {
                anchors.fill: parent
                source: card.ov.wallpaper
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(card.win.cardW * 2, card.win.cardH * 2)
                asynchronous: true
            }
            Repeater {
                model: ScriptModel { values: card.win.windowsOn(card.wsId) }
                Item {
                    id: mini
                    required property var modelData
                    readonly property var g: card.win.geom(modelData)
                    x: g.x * card.s; y: g.y * card.s
                    width: g.w * card.s; height: g.h * card.s
                    ScreencopyView {
                        id: cap
                        anchors.fill: parent
                        // kept between opens, so the strip shows the last picture instantly;
                        // a fresh one is taken once the open animation has finished
                        captureSource: kick ? null : mini.modelData.wayland
                        live: false
                        property bool kick: false
                        Connections {
                            target: card.win
                            // fresh picture once opened; a dead context (failed capture) is re-created instead
                            function onSettledChanged() {
                                if (!card.win.settled) return
                                if (cap.hasContent) cap.captureFrame()
                                else { cap.kick = true; Qt.callLater(() => cap.kick = false) }
                            }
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
            // "swap" hint while another desktop is held over this one
            Rectangle {
                anchors.fill: parent
                visible: card.dropHot && card.ov.dragKind === "desktop"
                color: Qt.alpha(card.c.surface, 0.55)
                Text {
                    anchors.centerIn: parent
                    text: "󰓡  swap"
                    color: card.c.on_surface
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 15
                    font.weight: Font.Bold
                }
            }
        }

        // remove (hover, like macOS)
        Rectangle {
            visible: hover.hovered && !card.dragging && card.ov.dragKind === "" && card.ov.spaces > 1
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
    }

    HoverHandler { id: hover; cursorShape: card.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor }
    // click = slide to it (stay in the overview), double-click = go there and close
    TapHandler {
        id: tap
        onTapped: (ev, button) => { if (!xHover.hovered && tapCount === 1) card.ov.gotoWorkspace(card.wsId, false) }
        onDoubleTapped: if (!xHover.hovered) card.ov.gotoWorkspace(card.wsId, true)
    }
    // drag = reorder desktops
    DragHandler {
        id: dragH
        target: body
        enabled: card.ov.spaces > 1
        dragThreshold: 10
        onCentroidChanged: {
            if (!active) return
            const g = card.win.toGlobal(card, centroid.position.x, centroid.position.y)
            card.ov.dragMove("desktop", { num: card.num, mon: card.win.screen?.name ?? "" }, g.x, g.y)
        }
        onActiveChanged: {
            if (active) return
            card.ov.dragEnd()
            body.x = 0; body.y = 0
        }
    }
}
