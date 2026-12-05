// Appearance: the backdrop (dim, blur), the panel (opacity, position) and fonts. Changes apply live.
// ↑ ↓ / Tab move, ← → change, Enter or Space toggles. On "Font", Enter opens the picker: type to filter the installed
// fonts (each shown in itself), ↑ ↓ choose, Enter picks.
import QtQuick
import "../../core"

FocusScope {
    id: tab
    property var face: null
    readonly property var c: face ? face.c : ({})
    readonly property string font: face ? face.font : ""
    readonly property string monoFont: face ? face.monoFont : ""
    readonly property var look: face && face.settings ? face.settings.appearance
                                : ({ dim: 0, blur: false, panelOpacity: 1, position: "upper", font: "", textSize: 1 })
    readonly property string rule: 'hl.layer_rule({ match = { namespace = "quickshell-spotlight-backdrop" }, blur = true, ignore_alpha = 0, no_anim = true })\n'
                                 + 'hl.layer_rule({ match = { namespace = "quickshell-spotlight-dim" }, no_anim = true })'
    property int current: 0
    property bool copied: false
    readonly property int count: 7

    function step(v, d, lo, hi) { return Math.round(Math.min(hi, Math.max(lo, v + d)) * 100) / 100 }
    // d: -1 / +1 from the arrows, 0 from Enter, Space or a click.
    function change(i, d) {
        if (i === 0 && d) face.set("appearance.dim", step(look.dim, d * 0.05, 0, 0.9))
        else if (i === 1) face.set("appearance.blur", !look.blur)
        else if (i === 2 && !d) { face.api.copy(rule); copied = true }
        else if (i === 3 && d) face.set("appearance.panelOpacity", step(look.panelOpacity, d * 0.05, 0.3, 1))
        else if (i === 4) face.set("appearance.position", look.position === "upper" ? "center" : "upper")
        else if (i === 5 && !d) openPicker()
        else if (i === 6 && d) face.set("appearance.textSize", step(look.textSize, d * 0.05, 0.85, 1.3))
    }
    onCurrentChanged: reveal(rows[current])
    readonly property var rows: [r0, r1, r2, r3, r4, r5, r6]
    function reveal(item) {
        if (!item) return
        const y = item.mapToItem(col, 0, 0).y
        const top = y - (current === 0 || current === 3 || current === 5 ? 30 : 6)   // keep the section title in view
        if (top < fl.contentY) fl.contentY = Math.max(0, top)
        else if (y + item.height + 6 > fl.contentY + fl.height) fl.contentY = y + item.height + 6 - fl.height
    }

    Keys.onPressed: event => {
        if (picking) return
        const k = event.key
        if (k === Qt.Key_Down || (k === Qt.Key_Tab && !event.modifiers)) current = (current + 1) % count
        else if (k === Qt.Key_Up || (k === Qt.Key_Backtab && !(event.modifiers & Qt.ControlModifier))) current = (current + count - 1) % count
        else if (k === Qt.Key_Left) change(current, -1)
        else if (k === Qt.Key_Right) change(current, 1)
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) change(current, 0)
        else return
        event.accepted = true
    }

    component Heading: Text {
        color: tab.c.primary
        font.family: tab.font
        font.pixelSize: 11
        font.bold: true
        font.letterSpacing: 1.2
        topPadding: 6
        leftPadding: 4
        bottomPadding: 2
    }

    Flickable {
        id: fl
        visible: !tab.picking
        anchors.fill: parent
        contentHeight: col.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: fl.width
            spacing: 6

            Heading { text: "BACKDROP" }
            SettingRow {
                id: r0
                width: parent.width; c: tab.c; font: tab.font
                on: tab.current === 0
                label: "Dim the screen behind"
                note: "Darkens everything under Spotlight so it stands out"
                onClicked: tab.current = 0
                Slider { c: tab.c; font: tab.font; value: tab.look.dim; from: 0; to: 0.9; onMoved: v => { tab.current = 0; tab.face.set("appearance.dim", v) } }
            }
            SettingRow {
                id: r1
                width: parent.width; c: tab.c; font: tab.font
                on: tab.current === 1
                label: "Blur the screen behind"
                note: "Needs the Hyprland rule below"
                onClicked: { tab.current = 1; tab.change(1, 0) }
                Toggle { c: tab.c; checked: tab.look.blur; onToggled: { tab.current = 1; tab.change(1, 0) } }
            }
            SettingRow {
                id: r2
                width: parent.width; c: tab.c; font: tab.font
                on: tab.current === 2
                label: "Copy the Hyprland blur rule"
                note: tab.copied ? "Copied: paste it into ~/.config/hypr/hyprland.lua" : "Enter copies the two lines blur needs"
                onClicked: { tab.current = 2; tab.change(2, 0) }
                Text { text: tab.copied ? "󰄬" : "󰆏"; color: tab.c.on_surface_variant; font.family: tab.monoFont; font.pixelSize: 16 }
            }
            Text {
                width: parent.width
                leftPadding: 14
                wrapMode: Text.WrapAnywhere
                text: tab.rule
                color: Qt.alpha(tab.c.on_surface_variant, 0.75)
                font.family: tab.monoFont
                font.pixelSize: 10
            }

            Heading { text: "PANEL" }
            SettingRow {
                id: r3
                width: parent.width; c: tab.c; font: tab.font
                on: tab.current === 3
                label: "Panel opacity"
                note: "Lower lets more of the screen show through"
                onClicked: tab.current = 3
                Slider { c: tab.c; font: tab.font; value: tab.look.panelOpacity; from: 0.3; to: 1; onMoved: v => { tab.current = 3; tab.face.set("appearance.panelOpacity", v) } }
            }
            SettingRow {
                id: r4
                width: parent.width; c: tab.c; font: tab.font
                on: tab.current === 4
                label: "Position"
                onClicked: tab.current = 4
                Choice {
                    c: tab.c; font: tab.font
                    options: ["Upper third", "Centre"]
                    index: tab.look.position === "center" ? 1 : 0
                    onPicked: i => { tab.current = 4; tab.face.set("appearance.position", i ? "center" : "upper") }
                }
            }

            Heading { text: "FONTS" }
            SettingRow {
                id: r5
                width: parent.width; c: tab.c; font: tab.font
                on: tab.current === 5
                label: "Font"
                note: "For the search bar, results and these settings. Enter to choose"
                onClicked: { tab.current = 5; tab.openPicker() }
                Text {
                    text: (tab.look.font || "Default") + "   ›"
                    color: tab.c.on_surface
                    font.family: tab.font
                    font.pixelSize: 14
                }
            }
            SettingRow {
                id: r6
                width: parent.width; c: tab.c; font: tab.font
                on: tab.current === 6
                label: "Text size"
                note: "Of the search bar and results"
                onClicked: tab.current = 6
                Slider { c: tab.c; font: tab.font; value: tab.look.textSize; from: 0.85; to: 1.3; onMoved: v => { tab.current = 6; tab.face.set("appearance.textSize", v) } }
            }
            Item { width: 1; height: 4 }
        }
    }

    // ---- the font picker ----
    property bool picking: false
    property int pickIdx: 0
    // "" first (the default), then the installed families matching what's typed: name-starts-with first.
    readonly property var fonts: {
        if (!picking) return []
        const q = fq.text.trim().toLowerCase()
        const seen = {}, head = [], rest = []
        for (const f of Qt.fontFamilies()) {
            if (!f || f.startsWith(".") || seen[f]) continue
            seen[f] = true
            const l = f.toLowerCase()
            if (!q) rest.push(f)
            else if (l.startsWith(q)) head.push(f)
            else if (l.indexOf(q) >= 0) rest.push(f)
        }
        return (q ? [] : [""]).concat(head, rest)
    }
    onFontsChanged: pickIdx = Math.min(pickIdx, Math.max(0, fonts.length - 1))
    onPickIdxChanged: fontList.positionViewAtIndex(pickIdx, ListView.Contain)

    function openPicker() {
        fq.text = ""
        picking = true
        pickIdx = Math.max(0, fonts.indexOf(look.font))
        Qt.callLater(() => fontList.positionViewAtIndex(pickIdx, ListView.Center))   // once the list is laid out
        fq.focusIn()
    }
    function closePicker() { picking = false; tab.forceActiveFocus() }
    function choose(i) {
        if (i < 0 || i >= fonts.length) return
        face.set("appearance.font", fonts[i])
        closePicker()
    }

    Column {
        visible: tab.picking
        anchors.fill: parent
        spacing: 8
        Row {
            spacing: 10
            Rectangle {
                width: backTxt.implicitWidth + 22
                height: 30
                radius: 15
                color: backPress.containsMouse ? Qt.alpha(tab.c.primary, 0.28) : Qt.alpha(tab.c.surface_container_high, 0.9)
                Behavior on color { ColorAnimation { duration: 110 } }
                Text { id: backTxt; anchors.centerIn: parent; text: "‹  Back"; color: tab.c.on_surface; font.family: tab.font; font.pixelSize: 12 }
                Press { id: backPress; hoverScale: 1.05; pressScale: 0.9; onClicked: tab.closePicker() }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: tab.fonts.length + (tab.fonts.length === 1 ? " font" : " fonts") + "   ·   ↑ ↓ choose, Enter picks"
                color: tab.c.on_surface_variant
                font.family: tab.font
                font.pixelSize: 11
            }
        }
        Field {
            id: fq
            width: parent.width; c: tab.c; font: tab.font
            label: "Font"; placeholder: "Type to filter: inter, mono, noto…"
            onNavigate: d => tab.pickIdx = Math.max(0, Math.min(tab.fonts.length - 1, tab.pickIdx + d))
            onTabbed: tab.pickIdx = Math.min(tab.fonts.length - 1, tab.pickIdx + 1)
            onSubmit: tab.choose(tab.pickIdx)
        }
        ListView {
            id: fontList
            width: parent.width
            height: parent.height - y
            clip: true
            spacing: 2
            model: tab.fonts
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 0
            delegate: Rectangle {
                id: fr
                required property var modelData
                required property int index
                readonly property bool sel: index === tab.pickIdx
                readonly property bool cur: modelData === tab.look.font
                width: fontList.width
                height: 36
                radius: 9
                color: sel ? Qt.alpha(tab.c.primary, 0.9) : fp.containsMouse ? Qt.alpha(tab.c.surface_container_high, 0.7) : "transparent"
                Behavior on color { ColorAnimation { duration: 90 } }
                Text {
                    x: 12
                    width: parent.width - 60
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: fr.modelData || "Default   (JetBrainsMono Nerd Font)"
                    font.family: fr.modelData || tab.monoFont
                    font.pixelSize: 15
                    color: fr.sel ? tab.c.on_primary : tab.c.on_surface
                }
                Text {
                    visible: fr.cur
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    text: "󰄬"
                    font.family: tab.monoFont
                    font.pixelSize: 16
                    color: fr.sel ? tab.c.on_primary : tab.c.primary
                }
                Press {
                    id: fp
                    hoverScale: 1
                    pressScale: 0.97
                    onPositionChanged: tab.pickIdx = fr.index
                    onClicked: tab.choose(fr.index)
                }
            }
        }
    }
}
