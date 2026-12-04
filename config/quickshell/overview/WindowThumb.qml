// One window in the spread: live capture that glides from where the window really is to its slot.
// Click = focus it. Drag onto a desktop in the strip = move it there. Hover x = close the window.
import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland

Item {
    id: thumb
    required property var toplevel
    required property var win
    required property var from     // real geometry on the monitor
    required property var to       // slot in the spread
    readonly property var c: win.c
    readonly property real p: win.p
    readonly property string address: "0x" + toplevel.address.replace(/^0x/, "")
    readonly property Item bodyItem: body
    readonly property var ov: win.ov
    // another window is being dragged over this one: dropping swaps the two (reorder)
    readonly property bool dropHot: ov.dragKind === "window" && !!ov.dragData && ov.dragData.address !== address
        && ov.dragData.mon === (win.screen?.name ?? "") && win.hit(body, ov.dragX, ov.dragY)

    // Laid out once at its final slot; the open/close motion is a pure GPU transform (no per-frame
    // resizing of the capture or re-clipping), so it stays smooth.
    x: to.x
    y: to.y
    width: to.w
    height: to.h
    transform: [
        Scale {
            origin.x: 0; origin.y: 0
            xScale: thumb.from.w / Math.max(1, thumb.to.w) * (1 - thumb.p) + thumb.p
            yScale: thumb.from.h / Math.max(1, thumb.to.h) * (1 - thumb.p) + thumb.p
        },
        Translate {
            x: (thumb.from.x - thumb.to.x) * (1 - thumb.p)
            y: (thumb.from.y - thumb.to.y) * (1 - thumb.p)
        }
    ]
    // hover / drag highlight, animated on its own so it never lags the motion
    property real hl: (hover.hovered && thumb.win.ov.open) || ma.drag.active || dropHot ? 1 : 0
    Behavior on hl { NumberAnimation { duration: 120 } }
    z: ma.drag.active ? 10 : hover.hovered ? 2 : 1

    // under the body, so the close button above it gets its clicks first
    MouseArea {
        id: ma
        anchors.fill: parent
        drag.target: body
        drag.threshold: 12
        onPositionChanged: mouse => {
            if (!drag.active) return
            // global position, so the other monitor's overlay can take the drop too
            const g = thumb.win.toGlobal(ma, mouse.x, mouse.y)
            thumb.ov.dragMove("window", { address: thumb.address, wsId: thumb.toplevel.workspace?.id ?? -1,
                mon: thumb.win.screen?.name ?? "", appId: thumb.toplevel.wayland?.appId ?? "" }, g.x, g.y)
        }
        onReleased: {
            if (drag.active) thumb.ov.dragEnd()
            body.x = 0; body.y = 0
        }
        onClicked: if (!drag.active && !closeHover.hovered) thumb.win.ov.focusWindow(thumb.address)
    }

    // the part that actually moves when dragging
    Item {
        id: body
        width: thumb.width
        height: thumb.height
        // hover zoom is multiplied by p, so while closing it melts away with the motion and the thumb
        // lands at exactly the real window's size (no 3% snap at the end)
        property real hz: hover.hovered && thumb.win.ov.open ? 1 : 0
        Behavior on hz { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
        property real dh: thumb.dropHot ? 1 : 0
        Behavior on dh { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
        property real dragScale: ma.drag.active ? Math.min(0.55, thumb.win.cardW * 1.4 / Math.max(1, thumb.width)) : 1
        Behavior on dragScale { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
        scale: dragScale * (1 + (0.03 * hz + 0.05 * dh) * thumb.p)
        opacity: ma.drag.active ? 0.85 : 1

        // soft shadow
        Rectangle {
            anchors.fill: parent
            anchors.margins: -2
            radius: 14
            color: "transparent"
            border.width: 3
            opacity: thumb.p
            border.color: Qt.tint(Qt.alpha("black", 0.25), Qt.alpha(thumb.c.primary, thumb.hl))
        }
        ClippingRectangle {
            anchors.fill: parent
            // on screen the corners go from Hyprland's 8px (closed) to 12px (open); undo the Scale transform
            radius: (8 + 4 * thumb.p) / Math.max(0.01, thumb.from.w / Math.max(1, thumb.to.w) * (1 - thumb.p) + thumb.p)
            // transparent until the first frame arrives: at open the thumb sits right on the real window,
            // so showing nothing is invisible, whereas a grey box + app icon flashed for a frame or two
            color: cap.hasContent || noFrame.stale ? thumb.c.surface_container : "transparent"
            ScreencopyView {
                id: cap
                anchors.fill: parent
                captureSource: thumb.win.visible ? thumb.toplevel.wayland : null
                live: thumb.win.ov.open
            }
            // still no frame after a while (capture failed) -> app icon
            Timer {
                id: noFrame
                property bool stale: false
                interval: 400
                running: thumb.win.visible && !cap.hasContent
                onTriggered: stale = true
                onRunningChanged: if (running) stale = false
            }
            IconImage {
                anchors.centerIn: parent
                visible: !cap.hasContent && noFrame.stale && source != ""
                implicitSize: Math.min(parent.width, parent.height) * 0.35
                source: {
                    const id = thumb.toplevel.wayland?.appId ?? ""
                    const e = DesktopEntries.heuristicLookup(id)
                    return Quickshell.iconPath(e?.icon ?? id, true)
                }
            }
        }

        // close window (hover)
        Rectangle {
            visible: hover.hovered && !ma.drag.active && thumb.p > 0.95
            x: -10; y: -10
            width: 26; height: 26; radius: 13
            color: closeHover.hovered ? thumb.c.error : thumb.c.surface_container_high
            border.width: 1
            border.color: Qt.alpha(thumb.c.outline, 0.6)
            Text {
                anchors.centerIn: parent
                text: "󰅖"
                color: closeHover.hovered ? thumb.c.surface : thumb.c.on_surface
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 14
            }
            HoverHandler { id: closeHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: thumb.win.ov.closeWindow(thumb.address) }
        }
    }

    // title under the window
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.bottom
        anchors.topMargin: 10
        visible: thumb.p > 0.9 && !ma.drag.active
        opacity: hover.hovered ? 1 : 0.0
        Behavior on opacity { NumberAnimation { duration: 140 } }
        width: Math.min(titleText.implicitWidth + 24, Math.max(160, thumb.width))
        height: 26
        radius: 13
        color: Qt.alpha(thumb.c.surface_container_high, 0.9)
        Text {
            id: titleText
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width - 24)
            elide: Text.ElideRight
            text: thumb.toplevel.title || thumb.toplevel.wayland?.appId || ""
            color: thumb.c.on_surface
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 13
        }
    }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
}
