// A quick-settings tile: round icon + title + subtitle; `on` fills it with the accent. Click = `clicked` (toggle),
// the chevron area on the right (when `more`) = `opened` (go to details). Like GNOME / Control Center tiles.
import QtQuick
import qs.services

Rectangle {
    id: t
    property int glyph: 0
    property string title: ""
    property string subtitle: ""
    property bool on: false
    property bool more: false
    signal clicked()
    signal opened()
    readonly property var c: Config.colors
    implicitWidth: 170
    implicitHeight: 56
    radius: 18
    color: on ? t.c.primary : m.containsMouse ? Qt.alpha(t.c.on_surface, 0.12) : Qt.alpha(t.c.on_surface, 0.07)
    Behavior on color { ColorAnimation { duration: 140 } }
    readonly property color fg: on ? t.c.on_primary : t.c.on_surface
    scale: m.pressed ? 0.97 : 1
    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }

    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: t.clicked() }
    Rectangle {
        id: bubble
        x: 8; anchors.verticalCenter: parent.verticalCenter
        width: 40; height: 40; radius: 20
        color: t.on ? Qt.alpha(t.c.on_primary, 0.12) : Qt.alpha(t.c.on_surface, 0.08)
        Label { anchors.centerIn: parent; text: t.glyph ? String.fromCodePoint(t.glyph) : ""; size: 18; color: t.fg }
    }
    Column {
        anchors { left: bubble.right; leftMargin: 10; right: chev.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
        spacing: 1
        Label { width: parent.width; text: t.title; size: 13; color: t.fg }
        Label { width: parent.width; visible: !!t.subtitle; text: t.subtitle; size: 11; font.weight: Font.Normal; color: t.fg; opacity: 0.75 }
    }
    Item {
        id: chev
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
        width: t.more ? 30 : 6
        Label { visible: t.more; anchors.centerIn: parent; text: String.fromCodePoint(0xF0142); size: 16; color: t.fg }
        MouseArea { enabled: t.more; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: t.opened() }
    }
}
