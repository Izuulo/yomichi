// A row of chips, one selected. Emits picked(i).
import QtQuick

Row {
    id: choice
    property var c: ({})
    property string font: ""
    property var options: []
    property int index: 0
    signal picked(int i)
    spacing: 6
    Repeater {
        model: choice.options
        Rectangle {
            required property var modelData
            required property int index
            readonly property bool sel: index === choice.index
            width: label.implicitWidth + 20
            height: 26
            radius: 13
            color: sel ? (choice.c.primary || "white") : Qt.alpha(choice.c.surface_container_high || "#333", 0.9)
            Text {
                id: label
                anchors.centerIn: parent
                text: modelData
                color: parent.sel ? (choice.c.on_primary || "black") : (choice.c.on_surface || "white")
                font.family: choice.font
                font.pixelSize: 12
            }
            MouseArea { anchors.fill: parent; onClicked: choice.picked(index) }
        }
    }
}
