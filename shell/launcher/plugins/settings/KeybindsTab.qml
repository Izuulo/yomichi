// Keybinds: the key that opens Spotlight (the core writes it to ~/.config/hypr/spotlight-binds.lua and reloads
// Hyprland) and the keys Spotlight handles itself. ↑ ↓ / Tab move, Enter / Space / a click edits a row, Backspace or
// Delete resets it to the default. While a row is being edited it takes every key; Esc cancels.
// "Shortcut" (the global key): ← → pick a modifier pill, ↑ ↓ flip it, any other key becomes the key, Enter saves.
// Modifiers are picked, not pressed: Hyprland takes Super combos before Spotlight sees them.
import QtQuick
import "../../core"
import "../../lib/keys.js" as Kb
import "../../lib/settings.js" as Settings

FocusScope {
    id: tab
    property var face: null
    readonly property var c: face ? face.c : ({})
    readonly property string font: face ? face.font : ""
    readonly property var api: face ? face.api : null
    readonly property var kb: face && face.settings ? face.settings.keybinds : Settings.defaults().keybinds
    readonly property var actions: [
        { id: "next", label: "Next result" },
        { id: "prev", label: "Previous result" },
        { id: "altRun", label: "Run the other way" },
        { id: "nextTab", label: "Next settings tab" },
        { id: "prevTab", label: "Previous settings tab" },
        { id: "guide", label: "Show the guide" }
    ]
    readonly property int count: 2 + actions.length
    property int current: 0
    property int editing: -1                    // the row taking keys, or -1
    property var mods: ({ super: true, ctrl: false, alt: false, shift: false })   // the Shortcut row while editing
    property string gkey: ""
    property int pill: 0
    readonly property var pillNames: ["super", "ctrl", "alt", "shift"]
    property int flashRow: -1
    property string flash: ""
    Timer { id: flashTimer; interval: 3500; onTriggered: tab.flashRow = -1 }
    function say(row, text) { flashRow = row; flash = text; flashTimer.restart() }

    Component.onCompleted: if (api) api.refreshHyprBinds()

    function combo() { return pillNames.filter(n => mods[n]).map(n => n.toUpperCase()).concat(gkey ? [gkey] : []).join(" + ") }
    function flip(n) { const m = Object.assign({}, mods); m[pillNames[n]] = !m[pillNames[n]]; mods = m }

    function edit(i) {
        current = i
        if (i === 0) { editing = -1; face.set("keybinds.global.tap", !kb.global.tap); return }
        if (i === 1) {
            const p = Kb.parse(kb.global.open)
            mods = p ? { super: p.super, ctrl: p.ctrl, alt: p.alt, shift: p.shift } : { super: true, ctrl: false, alt: false, shift: false }
            gkey = p ? p.key : ""
            pill = 0
        }
        editing = i
    }
    function reset(i) {
        const d = Settings.defaults().keybinds
        editing = -1
        if (i === 0) face.set("keybinds.global.tap", d.global.tap)
        else if (i === 1) face.set("keybinds.global.open", d.global.open)
        else saveApp(i, d.app[actions[i - 2].id])
    }
    function saveGlobal() {
        const cmb = combo()
        const v = Kb.validGlobal(cmb)
        if (!v.ok) { say(1, v.error); return }
        const used = Kb.hyprConflicts(cmb, api ? api.hyprBindList : [], [kb.global.open])
        if (used.length) { say(1, "Already bound in Hyprland: " + used.join(", ")); return }
        face.set("keybinds.global.open", Kb.formatHypr(Kb.parse(cmb)))
        editing = -1
    }
    function saveApp(i, cmb) {
        const v = Kb.validApp(cmb)
        if (!v.ok) { say(i, v.error); return false }
        const id = actions[i - 2].id
        const other = actions.find(a => a.id !== id && Kb.same(kb.app[a.id], cmb))
        if (other) { say(i, "Already used by “" + other.label + "”"); return false }
        face.set("keybinds.app." + id, Kb.format(Kb.parse(cmb)))
        return true
    }
    function globalKey(event) {
        const k = event.key
        if (k === Qt.Key_Escape) editing = -1
        else if (k === Qt.Key_Return || k === Qt.Key_Enter) saveGlobal()
        else if (k === Qt.Key_Left) pill = (pill + 3) % 4
        else if (k === Qt.Key_Right) pill = (pill + 1) % 4
        else if (k === Qt.Key_Up || k === Qt.Key_Down) flip(pill)
        else { const p = Kb.parse(Kb.fromEvent(event)); if (p) gkey = p.key }
    }

    Keys.onPressed: event => {
        const k = event.key
        if (editing === 1) globalKey(event)
        else if (editing >= 2) {
            if (k === Qt.Key_Escape && !event.modifiers) editing = -1
            else { const cmb = Kb.fromEvent(event); if (cmb && saveApp(editing, cmb)) editing = -1 }   // "" = a bare modifier: wait
        }
        else if (k === Qt.Key_Down || (k === Qt.Key_Tab && !event.modifiers)) current = (current + 1) % count
        else if (k === Qt.Key_Up || (k === Qt.Key_Backtab && !(event.modifiers & Qt.ControlModifier))) current = (current + count - 1) % count
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) edit(current)
        else if (k === Qt.Key_Backspace || k === Qt.Key_Delete) reset(current)
        else return
        event.accepted = true
    }

    component Heading: Text {
        color: tab.c.primary
        font.family: tab.font
        font.pixelSize: 11
        font.bold: true
        topPadding: 6
        leftPadding: 4
        bottomPadding: 2
    }
    component Chip: Rectangle {
        id: chip
        property string text: ""
        property bool lit: false
        property bool ring: false
        width: chipTxt.implicitWidth + 20
        height: 26
        radius: 8
        color: lit ? Qt.alpha(tab.c.primary, 0.9) : Qt.alpha(tab.c.surface_container_high, 0.9)
        border.width: 1
        border.color: ring ? tab.c.primary : Qt.alpha(tab.c.outline, 0.35)
        Text {
            id: chipTxt
            anchors.centerIn: parent
            text: chip.text
            color: chip.lit ? tab.c.on_primary : tab.c.on_surface
            font.family: tab.font
            font.pixelSize: 12
        }
    }

    Column {
        id: col
        width: parent.width
        spacing: 6

        Heading { text: "OPEN SPOTLIGHT" }
        SettingRow {
            width: col.width; c: tab.c; font: tab.font
            on: tab.current === 0
            label: "Tap Super"
            note: tab.flashRow === 0 ? tab.flash : ""
            onClicked: tab.edit(0)
            Toggle { c: tab.c; checked: tab.kb.global.tap; onToggled: tab.edit(0) }
        }
        SettingRow {
            width: col.width; c: tab.c; font: tab.font
            on: tab.current === 1
            label: "Shortcut"
            note: tab.flashRow === 1 ? tab.flash
                : tab.api && tab.api.hyprError ? "Couldn't apply: " + tab.api.hyprError
                : tab.editing === 1 ? "Pick the modifiers and a key" : ""
            noteColor: tab.flashRow === 1 || (tab.api && tab.api.hyprError) ? tab.c.error : null
            onClicked: if (tab.editing !== 1) tab.edit(1)
            Row {
                spacing: 6
                Repeater {
                    model: tab.editing === 1 ? tab.pillNames : []
                    Chip {
                        required property string modelData
                        required property int index
                        text: modelData.charAt(0).toUpperCase() + modelData.slice(1)
                        lit: !!tab.mods[modelData]
                        ring: index === tab.pill
                        Press { hoverScale: 1.05; pressScale: 0.9; onClicked: { tab.pill = index; tab.flip(index) } }
                    }
                }
                Chip {
                    text: tab.editing === 1 ? (tab.gkey ? Kb.label(tab.gkey) : "press a key") : Kb.label(tab.kb.global.open)
                    ring: tab.editing === 1
                }
                Chip {
                    visible: tab.editing === 1
                    text: "Save"
                    lit: true
                    Press { hoverScale: 1.05; pressScale: 0.9; onClicked: tab.saveGlobal() }
                }
            }
        }

        Item { width: 1; height: 4 }
        Heading { text: "INSIDE SPOTLIGHT" }
        Repeater {
            model: tab.actions
            SettingRow {
                required property var modelData
                required property int index
                readonly property int row: index + 2
                width: col.width; c: tab.c; font: tab.font
                on: tab.current === row
                label: modelData.label
                note: tab.flashRow === row ? tab.flash : tab.editing === row ? "Press the new keys" : ""
                noteColor: tab.flashRow === row ? tab.c.error : null
                onClicked: tab.edit(row)
                Chip {
                    text: tab.editing === row ? "…" : Kb.label(tab.kb.app[modelData.id])
                    ring: tab.editing === row
                }
            }
        }
    }
}
