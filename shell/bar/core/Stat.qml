// A number tile: small label above a big value ("Usage" / "63%").
import QtQuick
import qs.services

Rectangle {
    id: s
    property string label: ""
    property string value: ""
    property color tint: Config.colors.on_surface
    implicitWidth: 100
    implicitHeight: 54
    radius: 12
    color: Qt.alpha(Config.colors.surface_container, 0.7)
    Column {
        anchors.centerIn: parent
        spacing: 1
        Label { anchors.horizontalCenter: parent.horizontalCenter; text: s.label; size: 10; font.weight: Font.Normal; color: Config.colors.on_surface_variant }
        Label { anchors.horizontalCenter: parent.horizontalCenter; text: s.value; size: 17; font.weight: Font.Bold; color: s.tint }
    }
}
