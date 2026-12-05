// One row of a settings tab: label (+ note) on the left, a control on the right. Highlighted when it's `on`.
import QtQuick
import "../../core"

Rectangle {
    id: row
    property var c: ({})
    property string font: ""
    property bool on: false
    property string label: ""
    property string note: ""
    property var noteColor: null
    default property alias content: slot.data
    signal clicked()

    height: note ? 54 : 42
    radius: 10
    color: on ? Qt.alpha(c.primary || "#888", 0.16) : press.containsMouse ? Qt.alpha(c.surface_container_high || "#333", 0.6) : "transparent"
    Behavior on color { ColorAnimation { duration: 110 } }
    border.width: on ? 1 : 0
    border.color: Qt.alpha(c.primary || "#888", 0.5)

    Press { id: press; hoverScale: 1; pressScale: 0.985; onClicked: row.clicked() }
    Column {
        x: 14
        width: parent.width - slot.width - 40
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3
        Text { width: parent.width; text: row.label; elide: Text.ElideRight; color: row.c.on_surface || "white"; font.family: row.font; font.pixelSize: 14 }
        Text {
            width: parent.width
            visible: !!row.note
            text: row.note
            elide: Text.ElideRight
            color: row.noteColor || row.c.on_surface_variant || "grey"
            font.family: row.font
            font.pixelSize: 11
        }
    }
    Item {
        id: slot
        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
        width: childrenRect.width
        height: childrenRect.height
    }
}
