// A dropdown's title line: big title on the left, controls (toggles, buttons) on the right. Like Plasma's applet headers.
import QtQuick
import qs.services

Item {
    id: h
    property string title: ""
    property string subtitle: ""
    default property alias trailing: slot.data
    implicitWidth: 320
    implicitHeight: 40
    Column {
        anchors.verticalCenter: parent.verticalCenter
        x: 4
        width: slot.x - 12
        spacing: 1
        Label { width: parent.width; text: h.title; size: 15; font.weight: Font.Bold }
        Label { width: parent.width; visible: !!h.subtitle; text: h.subtitle; size: 11; font.weight: Font.Normal; color: Config.colors.on_surface_variant }
    }
    Row {
        id: slot
        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
        spacing: 8
    }
}
