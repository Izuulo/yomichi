// Spotlight Settings: unfolds out of the search bar (type "settings", or `ipc call spotlight face settings`).
// Tabs on the left (click, or the keys in Settings → Keybinds,
// Ctrl+Tab / Ctrl+Shift+Tab by default); each tab is its own file and saves through set(),
// which writes ~/.config/spotlight/settings.json at once: there is no Save button. Esc folds back to the search.
import QtQuick
import "../../core"
import "../../lib/keys.js" as Kb

FocusScope {
    id: face
    property var api: null
    property string arg: ""   // a tab to open on ("shortcuts"), or "fonts" for the font picker: `ipc call spotlight faceWith settings shortcuts`
    readonly property var c: api ? api.colors : ({})
    readonly property string font: api ? api.font : ""
    readonly property string monoFont: api ? api.monoFont : ""
    readonly property var settings: api ? api.settings : null
    implicitWidth: 980
    implicitHeight: 600

    readonly property var tabs: [
        { title: "Appearance", glyph: 0xF03D8, file: "AppearanceTab.qml" },
        { title: "Shortcuts", glyph: 0xF030C, file: "ShortcutsTab.qml" },
        { title: "Keybinds", glyph: 0xF0306, file: "KeybindsTab.qml" },
        { title: "Plugins", glyph: 0xF0431, file: "PluginsTab.qml" },
        { title: "Web", glyph: 0xF059F, file: "WebTab.qml" }
    ]
    property int tab: 0
    // Shown first in the guide (Ctrl+/) while this face is open.
    readonly property var guideKeys: {
        const app = settings ? settings.keybinds.app : {}
        const chips = c => { const l = Kb.label(c); return l === "None" ? [] : l.split("  ") }
        return [
            { keys: chips(app.nextTab), text: "Next tab" }, { keys: chips(app.prevTab), text: "Previous tab" },
            { keys: ["↑", "↓"], text: "Move in a tab" }, { keys: ["Enter"], text: "Change the row" },
            { keys: ["Esc"], text: "Back to the search" }
        ].filter(r => r.keys.length)
    }

    // Sets one setting by path ("appearance.dim") and saves; the core cleans it and applies it live.
    function set(path, value) {
        const next = JSON.parse(JSON.stringify(settings))
        const keys = path.split(".")
        let o = next
        for (let i = 0; i < keys.length - 1; i++) o = o[keys[i]]
        o[keys[keys.length - 1]] = value
        api.saveSettings(next)
    }
    function showTab() { page.setSource(tabs[tab].file, { face: face }) }
    onTabChanged: showTab()
    Component.onCompleted: {
        const i = tabs.findIndex(t => t.title.toLowerCase() === arg.toLowerCase())
        if (i > 0) tab = i; else showTab()
    }

    focus: true
    Keys.onPressed: event => {
        const app = settings ? settings.keybinds.app : null
        if (!app) return
        if (Kb.matches(app.nextTab, event)) tab = (tab + 1) % tabs.length
        else if (Kb.matches(app.prevTab, event)) tab = (tab + tabs.length - 1) % tabs.length
        else return
        event.accepted = true
    }

    Column {
        id: side
        x: 12; y: 12
        width: 200
        spacing: 4
        Repeater {
            model: face.tabs
            Rectangle {
                required property var modelData
                required property int index
                readonly property bool sel: index === face.tab
                width: side.width
                height: 42
                radius: 10
                color: sel ? Qt.alpha(face.c.primary, 0.9) : hover.containsMouse ? Qt.alpha(face.c.surface_container_high, 0.7) : "transparent"
                Text {
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCodePoint(modelData.glyph) + "   " + modelData.title
                    color: parent.sel ? face.c.on_primary : face.c.on_surface
                    font.family: face.font
                    font.pixelSize: 14
                }
                Behavior on color { ColorAnimation { duration: 110 } }
                Press {
                    id: hover
                    hoverScale: 1.02
                    pressScale: 0.94
                    onClicked: { face.tab = index; if (page.item) page.item.forceActiveFocus() }
                }
            }
        }
    }
    Rectangle { x: side.x + side.width + 11; y: 12; width: 1; height: face.height - 24; color: Qt.alpha(face.c.outline, 0.25) }

    Loader {
        id: page
        x: side.x + side.width + 24
        y: 12
        width: face.width - x - 14
        height: face.height - 24
        focus: true
        property bool fontsOnce: face.arg.toLowerCase() === "fonts"
        onLoaded: {
            item.forceActiveFocus()
            if (fontsOnce && item.openPicker) { fontsOnce = false; item.openPicker() }
        }
    }
}
