// Appearance: dim and blur behind Spotlight, the panel's opacity and its position. Changes apply live.
import QtQuick

FocusScope {
    id: tab
    property var face: null
    readonly property var c: face ? face.c : ({})
    readonly property string font: face ? face.font : ""
    readonly property var look: face && face.settings ? face.settings.appearance : ({ dim: 0, blur: false, panelOpacity: 1, position: "upper" })
    readonly property string rule: 'hl.layer_rule({ match = { namespace = "quickshell-spotlight-backdrop" }, blur = true, ignore_alpha = 0, no_anim = true })\n'
                                 + 'hl.layer_rule({ match = { namespace = "quickshell-spotlight-dim" }, no_anim = true })'
    property int current: 0
    property bool copied: false
    readonly property int count: 5

    function step(v, d, lo, hi) { return Math.round(Math.min(hi, Math.max(lo, v + d)) * 100) / 100 }
    // d: -1 / +1 from the arrows, 0 from Enter, Space or a click.
    function change(i, d) {
        if (i === 0 && d) face.set("appearance.dim", step(look.dim, d * 0.05, 0, 0.9))
        else if (i === 1) face.set("appearance.blur", !look.blur)
        else if (i === 2 && d) face.set("appearance.panelOpacity", step(look.panelOpacity, d * 0.05, 0.3, 1))
        else if (i === 3) face.set("appearance.position", look.position === "upper" ? "center" : "upper")
        else if (i === 4 && !d) { face.api.copy(rule); copied = true }
    }
    Keys.onPressed: event => {
        const k = event.key
        if (k === Qt.Key_Down || (k === Qt.Key_Tab && !event.modifiers)) current = (current + 1) % count
        else if (k === Qt.Key_Up || (k === Qt.Key_Backtab && !(event.modifiers & Qt.ControlModifier))) current = (current + count - 1) % count
        else if (k === Qt.Key_Left) change(current, -1)
        else if (k === Qt.Key_Right) change(current, 1)
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) change(current, 0)
        else return
        event.accepted = true
    }

    Column {
        width: parent.width
        spacing: 6
        SettingRow {
            width: parent.width; c: tab.c; font: tab.font
            on: tab.current === 0
            label: "Dim the screen behind"
            note: "Darkens everything under Spotlight so it stands out"
            onClicked: tab.current = 0
            Slider { c: tab.c; font: tab.font; value: tab.look.dim; from: 0; to: 0.9; onMoved: v => { tab.current = 0; tab.face.set("appearance.dim", v) } }
        }
        SettingRow {
            width: parent.width; c: tab.c; font: tab.font
            on: tab.current === 1
            label: "Blur the screen behind"
            note: "Needs the Hyprland rule below"
            onClicked: { tab.current = 1; tab.change(1, 0) }
            Toggle { c: tab.c; checked: tab.look.blur; onToggled: { tab.current = 1; tab.change(1, 0) } }
        }
        SettingRow {
            width: parent.width; c: tab.c; font: tab.font
            on: tab.current === 2
            label: "Panel opacity"
            note: "Lower lets more of the screen show through"
            onClicked: tab.current = 2
            Slider { c: tab.c; font: tab.font; value: tab.look.panelOpacity; from: 0.3; to: 1; onMoved: v => { tab.current = 2; tab.face.set("appearance.panelOpacity", v) } }
        }
        SettingRow {
            width: parent.width; c: tab.c; font: tab.font
            on: tab.current === 3
            label: "Position"
            onClicked: tab.current = 3
            Choice {
                c: tab.c; font: tab.font
                options: ["Upper third", "Centre"]
                index: tab.look.position === "center" ? 1 : 0
                onPicked: i => { tab.current = 3; tab.face.set("appearance.position", i ? "center" : "upper") }
            }
        }
        SettingRow {
            width: parent.width; c: tab.c; font: tab.font
            on: tab.current === 4
            label: "Copy the Hyprland blur rule"
            note: tab.copied ? "Copied: paste it into ~/.config/hypr/hyprland.lua" : "Enter copies the two lines blur needs"
            onClicked: { tab.current = 4; tab.change(4, 0) }
            Text { text: tab.copied ? "󰄬" : "󰆏"; color: tab.c.on_surface_variant; font.family: tab.font; font.pixelSize: 16 }
        }
        Text {
            width: parent.width
            leftPadding: 14
            wrapMode: Text.WrapAnywhere
            text: tab.rule
            color: Qt.alpha(tab.c.on_surface_variant, 0.75)
            font.family: tab.font
            font.pixelSize: 10
        }
    }
}
