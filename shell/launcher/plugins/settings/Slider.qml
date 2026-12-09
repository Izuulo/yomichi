// A 0..1-style slider with its value in percent. Emits moved(v), rounded to 0.01; the owner saves it.
import QtQuick

Item {
    id: s
    property var c: ({})
    property string font: ""
    property real value: 0
    property real from: 0
    property real to: 1
    signal moved(real v)
    width: 250
    height: 22
    readonly property real frac: Math.max(0, Math.min(1, (value - from) / (to - from)))

    Text {
        id: pct
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: 42
        horizontalAlignment: Text.AlignRight
        text: Math.round(s.value * 100) + "%"
        color: s.c.on_surface_variant || "grey"
        font.family: s.font
        font.pixelSize: 12
    }
    Rectangle {
        id: track
        x: 7
        anchors.verticalCenter: parent.verticalCenter
        width: s.width - pct.width - 24
        height: 4
        radius: 2
        color: Qt.alpha(s.c.outline || "#888", 0.4)
        Rectangle { width: track.width * s.frac; height: parent.height; radius: 2; color: s.c.primary || "white" }
        Rectangle {
            x: track.width * s.frac - 7
            anchors.verticalCenter: parent.verticalCenter
            width: 14; height: 14; radius: 7
            color: s.c.primary || "white"
            scale: drag.pressed ? 1.45 : drag.containsMouse ? 1.25 : 1
            Behavior on scale { NumberAnimation { duration: 198; easing.type: Easing.OutBack; easing.overshoot: 2.2 } }
        }
    }
    MouseArea {
        id: drag
        x: 0
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        width: track.width + 14
        height: s.height
        function at(mx) {
            const f = Math.min(1, Math.max(0, (mx - 7) / track.width))
            s.moved(Math.round((s.from + f * (s.to - s.from)) * 100) / 100)
        }
        onPressed: m => at(m.x)
        onPositionChanged: m => { if (pressed) at(m.x) }
    }
}
