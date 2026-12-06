// A row of chips, one selected. Emits picked(i).
import QtQuick
import "../../core"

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
            color: sel ? (choice.c.primary || "white")
                 : press.containsMouse ? Qt.alpha(choice.c.primary || "white", 0.28) : Qt.alpha(choice.c.surface_container_high || "#333", 0.9)
            Behavior on color { ColorAnimation { duration: 110 } }
            onSelChanged: if (sel) press.pulse()   // a bounce also when it changes from the keyboard
            Text {
                id: label
                anchors.centerIn: parent
                text: modelData
                color: parent.sel ? (choice.c.on_primary || "black") : (choice.c.on_surface || "white")
                font.family: choice.font
                font.pixelSize: 12
            }
            Press { id: press; hoverScale: 1.06; pressScale: 0.88; onClicked: choice.picked(index) }
        }
    }
}
