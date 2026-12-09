// A horizontal slider (from..to). Drag, click, or scroll (±step). Emits moved(v); the owner applies it.
// released() follows when the value has settled (the drag let go, or a wheel step), for owners that only apply then.
// `suffix` text (e.g. "64%") sits on the right; empty hides it.
import QtQuick
import qs.services

Item {
    id: s
    property real value: 0
    property real from: 0
    property real to: 1
    property real step: 0.05
    property string suffix: Math.round(value * 100) + "%"
    property bool dim: false
    signal moved(real v)
    signal released()
    implicitWidth: 260
    implicitHeight: 22
    readonly property real frac: Math.max(0, Math.min(1, (value - from) / (to - from)))
    readonly property var c: Config.colors

    Label {
        id: pct
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: s.suffix ? 42 : 0
        visible: !!s.suffix
        horizontalAlignment: Text.AlignRight
        text: s.suffix
        size: 11
        color: s.c.on_surface_variant
    }
    Rectangle {
        id: track
        x: 7
        anchors.verticalCenter: parent.verticalCenter
        width: s.width - pct.width - (s.suffix ? 22 : 14)
        height: 6
        radius: 3
        color: Qt.alpha(s.c.outline, 0.35)
        Rectangle { width: track.width * s.frac; height: parent.height; radius: 3; color: s.dim ? s.c.on_surface_variant : s.c.primary }
        Rectangle {
            x: track.width * s.frac - 7
            anchors.verticalCenter: parent.verticalCenter
            width: 14; height: 14; radius: 7
            color: s.dim ? s.c.on_surface_variant : s.c.primary
            scale: drag.pressed ? 1.35 : drag.containsMouse ? 1.15 : 1
            Behavior on scale { Anim { kind: "spatialFast" } }
        }
    }
    MouseArea {
        id: drag
        width: track.width + 14
        height: s.height
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        function at(mx) {
            const f = Math.min(1, Math.max(0, (mx - 7) / track.width))
            s.moved(Math.round((s.from + f * (s.to - s.from)) * 100) / 100)
        }
        onPressed: m => at(m.x)
        onPositionChanged: m => { if (pressed) at(m.x) }
        onReleased: s.released()
        onWheel: ev => {
            s.moved(Math.max(s.from, Math.min(s.to, Math.round((s.value + (ev.angleDelta.y > 0 ? s.step : -s.step)) * 100) / 100)))
            s.released()
        }
    }
}
