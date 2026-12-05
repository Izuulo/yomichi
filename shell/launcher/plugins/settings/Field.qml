// A labelled one-line text field for the settings forms. Up/Down/Shift+Tab -> navigate(±1), Tab -> tabbed(),
// Enter -> submit(), Esc -> cancel(); Ctrl+anything is left to the face (Ctrl+Tab switches tabs).
import QtQuick

Rectangle {
    id: field
    property var c: ({})
    property string font: ""
    property string label: ""
    property string placeholder: ""
    property alias text: input.text
    readonly property bool on: input.activeFocus
    signal navigate(int d)
    signal submit()
    signal cancel()
    signal tabbed()
    signal focused()
    function focusIn() { input.forceActiveFocus(); input.cursorPosition = input.text.length }

    height: 40
    radius: 10
    color: Qt.alpha(c.surface_container_high || "#333", on ? 0.95 : 0.5)
    border.width: 1
    border.color: on ? (c.primary || "white") : Qt.alpha(c.outline || "#888", 0.3)

    MouseArea { anchors.fill: parent; onClicked: field.focusIn() }
    Text {
        id: lbl
        x: 12
        width: 100
        anchors.verticalCenter: parent.verticalCenter
        text: field.label
        color: field.c.on_surface_variant || "grey"
        font.family: field.font
        font.pixelSize: 13
    }
    TextInput {
        id: input
        anchors { left: lbl.right; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        color: field.c.on_surface || "white"
        selectionColor: field.c.primary || "white"
        selectedTextColor: field.c.on_primary || "black"
        font.family: field.font
        font.pixelSize: 14
        clip: true
        selectByMouse: true
        onActiveFocusChanged: if (activeFocus) field.focused()
        Text {
            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            visible: !input.text
            text: field.placeholder
            elide: Text.ElideRight
            color: Qt.alpha(field.c.on_surface_variant || "grey", 0.5)
            font: input.font
        }
        Keys.onPressed: event => {
            if (event.modifiers & Qt.ControlModifier) return
            const k = event.key
            if (k === Qt.Key_Down) field.navigate(1)
            else if (k === Qt.Key_Up || k === Qt.Key_Backtab) field.navigate(-1)
            else if (k === Qt.Key_Tab) field.tabbed()
            else if (k === Qt.Key_Return || k === Qt.Key_Enter) field.submit()
            else if (k === Qt.Key_Escape) field.cancel()
            else return
            event.accepted = true
        }
    }
}
