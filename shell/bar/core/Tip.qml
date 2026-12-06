// A small tooltip under its parent, shown after a short hover.
import QtQuick
import qs.services

Rectangle {
    id: t
    property bool show: false
    property string text: ""
    visible: opacity > 0
    opacity: show && delay.ready ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 120 } }
    anchors { top: parent.bottom; topMargin: 6; horizontalCenter: parent.horizontalCenter }
    width: l.implicitWidth + 16; height: 24; radius: 8
    color: Config.colors.surface_container_high
    border.width: 1; border.color: Qt.alpha(Config.colors.outline, 0.3)
    z: 100
    Label { id: l; anchors.centerIn: parent; text: t.text; size: 11; font.weight: Font.Normal }
    Timer { id: delay; property bool ready: false; interval: 450; running: t.show; onTriggered: ready = true }
    onShowChanged: if (!show) delay.ready = false
}
