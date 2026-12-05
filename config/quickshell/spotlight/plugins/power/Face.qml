// Power face: unfolds out of Spotlight (type "power"/"shutdown", or `ipc call spotlight face power`).
// Left/Right/Tab move, Enter or a click runs the button, Esc folds back to the search.
import QtQuick

FocusScope {
    id: face
    property var api: null
    readonly property var c: api ? api.colors : ({})
    implicitWidth: 680
    implicitHeight: 150
    property int current: 0
    readonly property string home: api ? api.home : ""
    readonly property var buttons: [
        { label: "Lock", glyph: 0xF033E, argv: [home + "/.config/hypr/scripts/lock.sh"] },
        { label: "Suspend", glyph: 0xF0904, argv: ["systemctl", "suspend"] },
        { label: "Log out", glyph: 0xF0343, argv: ["hyprctl", "dispatch", "hl.dsp.exit()"] },
        { label: "Reboot", glyph: 0xF0709, argv: ["systemctl", "reboot"] },
        { label: "Shut down", glyph: 0xF0425, argv: ["systemctl", "poweroff"] }
    ]
    function run(i) { face.api.run(buttons[i].argv); face.api.close() }

    focus: true
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) current = (current + 1) % buttons.length
        else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) current = (current + buttons.length - 1) % buttons.length
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) run(current)
        else return
        event.accepted = true
    }

    Row {
        anchors.centerIn: parent
        spacing: 12
        Repeater {
            model: face.buttons
            Rectangle {
                id: btn
                required property var modelData
                required property int index
                readonly property bool on: index === face.current
                width: 116; height: 110
                radius: 14
                color: on ? Qt.alpha(face.c.primary, 0.9) : Qt.alpha(face.c.surface_container_high, 0.7)
                Column {
                    anchors.centerIn: parent
                    spacing: 8
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: String.fromCodePoint(btn.modelData.glyph)
                        font.family: face.api ? face.api.font : ""
                        font.pixelSize: 30
                        color: btn.on ? face.c.on_primary : face.c.on_surface
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: btn.modelData.label
                        font.family: face.api ? face.api.font : ""
                        font.pixelSize: 13
                        color: btn.on ? face.c.on_primary : face.c.on_surface
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPositionChanged: face.current = btn.index
                    onClicked: face.run(btn.index)
                }
            }
        }
    }
}
