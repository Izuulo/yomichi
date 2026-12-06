// A thick slider with its icon inside the track (GNOME / Control Center style). The fill grows from the left.
// The icon, label and value are drawn twice: light on the track, dark (on_primary) clipped to the fill, so text
// stays readable wherever the fill edge is. Click the icon for `iconClicked` (mute). Drag, click or scroll to set.
import QtQuick
import Quickshell.Widgets
import qs.services

Item {
    id: s
    property real value: 0
    property real from: 0
    property real to: 1
    property real step: 0.05
    property int glyph: 0
    property string icon: ""              // app icon (path) instead of the glyph
    property string text: ""              // optional label inside the track, after the icon
    property string suffix: Math.round(frac * 100) + "%"
    property bool dim: false              // muted: grey fill
    signal moved(real v)
    signal iconClicked()
    implicitWidth: 300
    implicitHeight: 40
    readonly property real frac: Math.max(0, Math.min(1, (value - from) / (to - from)))
    readonly property var c: Config.colors
    property real fillW: Math.max(height, width * frac)
    Behavior on fillW { enabled: !drag.pressed; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    component Content: Item {
        id: ct
        property color fg: "white"
        width: s.width; height: s.height
        Label {
            x: (s.height - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            visible: !s.icon
            text: s.glyph ? String.fromCodePoint(s.glyph) : ""
            size: s.height * 0.42
            color: ct.fg
        }
        IconImage {
            visible: !!s.icon
            x: (s.height - implicitSize) / 2
            anchors.verticalCenter: parent.verticalCenter
            implicitSize: s.height * 0.55
            source: s.icon
        }
        Label {
            visible: !!s.text
            x: s.height
            width: s.width - x - sfx.implicitWidth - 26
            anchors.verticalCenter: parent.verticalCenter
            text: s.text
            size: s.height >= 38 ? 12 : 11
            color: ct.fg
        }
        Label {
            id: sfx
            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            text: s.suffix
            size: 11
            color: ct.fg
            opacity: 0.85
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Qt.alpha(s.c.on_surface, 0.08)
    }
    Content { fg: s.c.on_surface }
    Item {
        width: s.fillW; height: s.height
        clip: true
        Rectangle {
            width: s.fillW; height: s.height; radius: height / 2
            color: s.dim ? Qt.alpha(s.c.on_surface_variant, 0.55) : s.c.primary
        }
        Content { fg: s.dim ? s.c.surface : s.c.on_primary }
    }
    MouseArea {
        width: s.height; height: s.height
        cursorShape: Qt.PointingHandCursor
        onClicked: s.iconClicked()
    }
    MouseArea {
        id: drag
        anchors.fill: parent
        anchors.leftMargin: s.height
        cursorShape: Qt.PointingHandCursor
        function at(mx) {
            const f = Math.min(1, Math.max(0, (mx + s.height) / s.width))
            s.moved(Math.round((s.from + f * (s.to - s.from)) * 100) / 100)
        }
        onPressed: m => at(m.x)
        onPositionChanged: m => { if (pressed) at(m.x) }
        onWheel: ev => s.moved(Math.max(s.from, Math.min(s.to, Math.round((s.value + (ev.angleDelta.y > 0 ? s.step : -s.step)) * 100) / 100)))
    }
}
