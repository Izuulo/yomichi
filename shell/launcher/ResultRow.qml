// One result: icon (or Nerd Font glyph), title, dim subtitle. Highlighted when selected.
import QtQuick

Rectangle {
    id: row
    property var entry: null
    required property var api
    property bool selected: false
    signal clicked()
    signal hovered()
    readonly property var c: api.colors
    readonly property color fg: selected ? c.on_primary : c.on_surface

    radius: 10
    color: selected ? Qt.alpha(c.primary, 0.9) : "transparent"

    Image {
        id: icon
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 28; height: 28
        sourceSize: Qt.size(56, 56)
        asynchronous: false   // must stay sync: image://icon off the GUI thread aborts quickshell (QPixmap); also no blink
        source: row.entry && row.entry.icon ? row.api.icon(row.entry.icon) : ""
        visible: status === Image.Ready
    }
    Text {
        visible: !icon.visible
        anchors.centerIn: icon
        text: row.entry && row.entry.glyph ? row.entry.glyph : String.fromCodePoint(0xF0214)   // file
        font.family: row.api.font
        font.pixelSize: 20
        color: row.fg
    }
    Text {
        id: title
        anchors { left: icon.right; leftMargin: 12; verticalCenter: parent.verticalCenter }
        width: Math.min(implicitWidth, row.width - 64 - (sub.visible ? 160 : 0))
        elide: Text.ElideRight
        text: row.entry ? row.entry.title : ""
        font.family: row.api.font
        font.pixelSize: 15
        color: row.fg
    }
    Text {
        id: sub
        anchors { left: title.right; leftMargin: 10; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
        visible: !!(row.entry && row.entry.subtitle)
        text: visible ? row.entry.subtitle : ""
        elide: Text.ElideMiddle
        font.family: row.api.font
        font.pixelSize: 12
        color: row.fg
        opacity: 0.6
    }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: row.clicked()
        onPositionChanged: row.hovered()   // only on real pointer motion, not when rows slide under a parked cursor
    }
}
