// Click feedback for anything clickable, used in place of a MouseArea: it grows a little under the pointer,
// squeezes while pressed and springs back with a small overshoot on release. `pulse()` plays the squeeze and bounce
// without the mouse (for a change made from the keyboard). It scales `target`, by default the item it's in.
//   Rectangle { color: press.containsMouse ? hoverColor : baseColor;  Press { id: press; onClicked: ... } }
import QtQuick

MouseArea {
    id: m
    property Item target: parent
    property real hoverScale: 1.04   // 1 for wide rows, where growing would shove into neighbours
    property real pressScale: 0.92
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

    readonly property real want: !enabled ? 1 : pressed ? pressScale : containsMouse ? hoverScale : 1
    onWantChanged: settle(want, pressed)

    function settle(to, squeeze) {
        if (!target) return
        bounce.stop()
        anim.stop()
        anim.to = to
        anim.duration = squeeze ? 70 : 380
        anim.easing.type = squeeze ? Easing.OutQuad : Easing.OutBack
        anim.start()
    }
    function pulse() {
        if (!target) return
        anim.stop()
        bounce.stop()
        back.to = want
        bounce.start()
    }

    NumberAnimation { id: anim; target: m.target; property: "scale"; easing.overshoot: 2.4 }
    SequentialAnimation {
        id: bounce
        NumberAnimation { target: m.target; property: "scale"; to: m.pressScale; duration: 70; easing.type: Easing.OutQuad }
        NumberAnimation { id: back; target: m.target; property: "scale"; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 2.4 }
    }
}
