// Power face: unfolds out of Spotlight (type "power"/"shutdown", or `ipc call spotlight face power`).
// Left/Right/Tab move, Enter or a click runs the button (not in the first 300 ms, never on key repeat), Esc folds back to the search.
import QtQuick
import "../../core"

FocusScope {
    id: face
    property var api: null
    readonly property var c: api ? api.colors : ({})
    implicitWidth: 680
    implicitHeight: 150
    property int current: 0
    // Shown first in the guide (Ctrl+/) while this face is open.
    readonly property var guideKeys: [
        { keys: ["←", "→"], text: "Pick" }, { keys: ["Tab"], text: "Next" },
        { keys: ["Enter"], text: "Run it" }, { keys: ["Esc"], text: "Back to the search" }
    ]
    readonly property string home: api ? api.home : ""
    // Caelestia hosts Spotlight with flat icons: monochrome Material Symbols instead of the icon theme's coloured ones.
    readonly property bool flat: api ? api.flatIcons === true : false
    readonly property var buttons: [
        { label: "Lock", icon: "system-lock-screen", sym: "lock", glyph: 0xF033E, argv: [home + "/.config/hypr/scripts/lock.sh"] },
        { label: "Suspend", icon: "xfsm-suspend", sym: "bedtime", glyph: 0xF0904, argv: ["systemctl", "suspend"] },
        { label: "Log out", icon: "xfsm-logout", sym: "logout", glyph: 0xF0343, argv: ["hyprctl", "dispatch", "hl.dsp.exit()"] },
        { label: "Reboot", icon: "xfsm-reboot", sym: "restart_alt", glyph: 0xF0709, argv: ["systemctl", "reboot"] },
        { label: "Shut down", icon: "xfsm-shutdown", sym: "power_settings_new", glyph: 0xF0425, argv: ["systemctl", "poweroff"] }
    ]
    // Safety: these buttons lock, log out or power off. A held Enter (key repeat) or a double-click
    // on the "Open Power" result must not fall through into the face, so nothing runs until the
    // face has been open for 300 ms, and key repeats never run a button. Space is not an activator.
    property bool armed: false
    Timer { interval: 300; running: true; onTriggered: face.armed = true }
    function run(i) {
        if (!armed) return
        face.api.run(buttons[i].argv); face.api.close()
    }

    focus: true
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) current = (current + 1) % buttons.length
        else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) current = (current + buttons.length - 1) % buttons.length
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { if (!event.isAutoRepeat) run(current) }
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
                // Selection is a light tint plus an outline, not a solid primary fill: icon themes like
                // WhiteSur-dark draw white icons, which vanish on a white (primary) button.
                // Flat style: wireframe buttons, see-through like the rest of the window; the selected one gets the accent outline.
                color: face.flat ? (on ? Qt.alpha(face.c.primary, 0.1) : "transparent")
                    : on ? Qt.alpha(face.c.on_surface, 0.16) : Qt.alpha(face.c.surface_container_high, 0.7)
                border.width: face.flat ? (on ? 2 : 1) : on ? 1.5 : 0
                border.color: face.flat ? (on ? face.c.primary : Qt.alpha(face.c.on_surface, 0.28)) : Qt.alpha(face.c.on_surface, 0.45)
                Column {
                    anchors.centerIn: parent
                    spacing: 8
                    Image {   // the icon theme's (e.g. WhiteSur's macOS-style) icon; the glyph is the fallback
                        id: themed
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 48; height: 48
                        sourceSize: Qt.size(96, 96)
                        source: face.api ? face.api.icon(btn.modelData.icon) : ""
                        visible: !face.flat && status === Image.Ready
                    }
                    Text {   // flat style: one monochrome Material Symbol, the same weight on every button
                        visible: face.flat
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: btn.modelData.sym
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 40
                        font.weight: Font.Light
                        color: btn.on ? face.c.primary : face.c.on_surface
                    }
                    Text {
                        visible: !face.flat && !themed.visible
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: String.fromCodePoint(btn.modelData.glyph)
                        font.family: face.api ? face.api.monoFont : ""
                        font.pixelSize: 30
                        color: face.c.on_surface
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: btn.modelData.label
                        font.family: face.api ? face.api.font : ""
                        font.pixelSize: 13
                        color: face.flat && btn.on ? face.c.primary : face.c.on_surface
                    }
                }
                Press {
                    hoverScale: 1.05
                    pressScale: 0.9
                    onPositionChanged: face.current = btn.index
                    onClicked: face.run(btn.index)
                }
            }
        }
    }
}
