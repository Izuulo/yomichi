// Colours (matugen, the same file the lock screen, Spotlight and the overview read) and the bar's settings
// (~/.config/menubar/settings.json, or $MENUBAR_SETTINGS). A broken hand edit keeps the last good settings.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../lib/settings.js" as Settings
import "../lib/screens.js" as Screens

Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME")
    readonly property bool dev: Quickshell.env("MENUBAR_DEV") === "1"
    // Text font = Spotlight's (Settings → Appearance → Fonts), so the bar and the launcher match. Icons come from
    // JetBrainsMono Nerd Font Propo through menubar's own fontconfig (fonts/fonts.conf, FONTCONFIG_FILE from bar.sh).
    readonly property string font: spotlightFont || "JetBrainsMono Nerd Font"
    property string spotlightFont: ""
    // Spotlight's panel opacity and text size, so the edit panel looks like Spotlight unfolding
    property real spotlightOpacity: 0.86
    property real spotlightTextScale: 1
    FileView {
        path: root.home + "/.config/spotlight/settings.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const a = JSON.parse(text()).appearance || {}
                root.spotlightFont = a.font || ""
                root.spotlightOpacity = typeof a.panelOpacity === "number" ? a.panelOpacity : 0.86
                root.spotlightTextScale = typeof a.textSize === "number" ? a.textSize : 1
            } catch (e) {}
        }
    }
    readonly property real barScale: settings.bar && settings.bar.scale ? settings.bar.scale : 1
    // everything on the bar zooms together (settings.json bar.scale); dropdown panels keep their size
    readonly property int barHeight: Math.round(34 * barScale)

    property var colors: ({
        primary: "#aec9eb", on_primary: "#0c0e12", primary_container: "#2a3a4f", secondary: "#bcc7db",
        tertiary: "#d8bde3", surface: "#111318", surface_container: "#1d2024", surface_container_high: "#272a2f",
        on_surface: "#e2e2e9", on_surface_variant: "#c3c6cf", outline: "#8d9199", error: "#ffb4ab"
    })
    FileView {
        path: root.home + "/.config/quickshell/lockscreen/colors.json"
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
        onLoaded: { try { root.colors = Object.assign({}, root.colors, JSON.parse(text())) } catch (e) {} }
    }

    readonly property string settingsPath: Quickshell.env("MENUBAR_SETTINGS") || root.home + "/.config/menubar/settings.json"
    property var settings: Settings.defaults(Hypr.main)
    // A saved bar whose layout the main screen borrows when no connected screen has one (settings.js fallbackKey)
    readonly property string fallbackKey: dev ? "" : Settings.fallbackKey(settings.bars, Quickshell.screens.map(s => s.name))
    // monitor -> { left, right }. The dev copy (MENUBAR_DEV) shows the first configured layout on its own monitor
    // only, so it never draws over the real bar.
    readonly property var bars: {
        if (!dev && !fallbackKey) return settings.bars
        const k = dev ? Object.keys(settings.bars)[0] : fallbackKey
        const o = dev ? {} : Object.assign({}, settings.bars)
        o[Hypr.main] = k ? settings.bars[k] : { left: [], right: [] }
        return o
    }
    // The `bars` key a screen's bar is stored under. The dev copy and a fallback bar draw another key's layout
    // (see `bars`), so edits there go to that key.
    function keyFor(mon) {
        if (fallbackKey && mon === Hypr.main) return fallbackKey
        if (!dev) return mon
        const k = Object.keys(settings.bars)[0]
        return k || mon
    }
    FileView {
        id: settingsFile
        path: root.settingsPath
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
        onLoaded: {
            const t = text()
            if (!t.trim()) { root.settings = Settings.defaults(Hypr.main); return }
            try {
                const raw = JSON.parse(t)
                root.settings = Settings.normalize(raw, Hypr.main)
                if (!raw.bars) root.save(root.settings)   // schema 1 -> 2, written once
            }
            catch (e) { console.warn("menubar: settings.json is not valid JSON, keeping the last good settings:", e) }
        }
    }
    function save(next) {
        settings = Settings.normalize(next, Hypr.main)
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")"', "sh", root.settingsPath])
        settingsFile.setText(JSON.stringify(settings, null, 2) + "\n")
    }
    function set(key, value) {
        const n = JSON.parse(JSON.stringify(settings))
        const keys = key.split(".")
        let o = n
        for (let i = 0; i < keys.length - 1; i++) o = o[keys[i]]
        o[keys[keys.length - 1]] = value
        save(n)
    }

    // runs a command line through sh (for user-ish commands like "kitty -e btop")
    function sh(cmd) { Quickshell.execDetached(["sh", "-c", cmd]) }
}
