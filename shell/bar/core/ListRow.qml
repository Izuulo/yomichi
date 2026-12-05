// A clickable list row: glyph (Nerd Font) or icon on the left, title + optional subtitle, anything on the right.
// `active` gives it the selected look (e.g. the connected network, the default device).
import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.services

Rectangle {
    id: row
    property int glyph: 0
    property string icon: ""            // icon name or path; used when glyph is 0
    property string title: ""
    property string subtitle: ""
    property bool active: false
    property bool clickable: true
    default property alias trailing: slot.data
    signal clicked()
    signal rightClicked()
    readonly property var c: Config.colors
    readonly property alias hovered: m.containsMouse

    implicitWidth: 320
    implicitHeight: subtitle ? 46 : 36
    radius: 10
    color: active ? Qt.alpha(c.primary, 0.14) : m.containsMouse && clickable ? Qt.alpha(c.surface_container_high, 0.8) : "transparent"
    border.width: active ? 1 : 0
    border.color: Qt.alpha(c.primary, 0.45)
    Behavior on color { ColorAnimation { duration: 110 } }

    MouseArea {
        id: m
        anchors.fill: parent
        hoverEnabled: true
        enabled: row.clickable
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: row.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: ev => ev.button === Qt.RightButton ? row.rightClicked() : row.clicked()
    }
    Item {
        id: lead
        x: 10
        width: 22; height: 22
        anchors.verticalCenter: parent.verticalCenter
        Label { anchors.centerIn: parent; visible: row.glyph > 0; text: row.glyph > 0 ? String.fromCodePoint(row.glyph) : ""; size: 16; color: row.active ? row.c.primary : row.c.on_surface }
        IconImage { anchors.fill: parent; visible: row.glyph === 0 && row.icon !== ""; source: row.icon.startsWith("/") ? "file://" + row.icon : row.icon.startsWith("file:") || row.icon.startsWith("image:") ? row.icon : Quickshell.iconPath(row.icon, "application-x-executable") }
    }
    Column {
        x: lead.x + lead.width + 10
        width: slot.x - x - 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Label { width: parent.width; text: row.title; size: 13; color: row.c.on_surface }
        Label { width: parent.width; visible: !!row.subtitle; text: row.subtitle; size: 11; font.weight: Font.Normal; color: row.c.on_surface_variant }
    }
    Row {
        id: slot
        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
        spacing: 6
    }
}
