// A thin horizontal bar for a 0..1 value (cpu core, memory, battery).
import QtQuick
import qs.services

Rectangle {
    id: m
    property real value: 0
    property color fill: Config.colors.primary
    implicitWidth: 100
    implicitHeight: 6
    radius: height / 2
    color: Qt.alpha(Config.colors.outline, 0.3)
    Rectangle {
        width: Math.max(parent.height, parent.width * Math.max(0, Math.min(1, m.value)))
        height: parent.height
        radius: parent.radius
        color: m.fill
        visible: m.value > 0.001
        Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
    }
}
