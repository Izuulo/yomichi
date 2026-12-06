// Colours (matugen, the same file the lock screen, Spotlight and the overview read) and the bar's settings
// (~/.config/menubar/settings.json, or $MENUBAR_SETTINGS). A broken hand edit keeps the last good settings.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../lib/settings.js" as Settings

Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME")
    readonly property bool dev: Quickshell.env("MENUBAR_DEV") === "1"
    // Text font = Spotlight's (Settings → Appearance → Fonts), so the bar and the launcher match. Icons come from
    // JetBrainsMono Nerd Font Propo through menubar's own fontconfig (fonts/fonts.conf, FONTCONFIG_FILE from bar.sh).
    readonly property string font: spotlightFont || "JetBrainsMono Nerd Font"
    property string spotlightFont: ""
    FileView {
        path: root.home + "/.config/spotlight/settings.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.spotlightFont = (JSON.parse(text()).appearance || {}).font || "" } catch (e) {} }
    }
    readonly property int barHeight: 34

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
    property var settings: Settings.defaults()
    FileView {
        id: settingsFile
        path: root.settingsPath
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
        onLoaded: {
            const t = text()
            if (!t.trim()) { root.settings = Settings.defaults(); return }
            try { root.settings = Settings.normalize(JSON.parse(t)) }
            catch (e) { console.warn("menubar: settings.json is not valid JSON, keeping the last good settings:", e) }
        }
    }
    function save(next) {
        settings = Settings.normalize(next)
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
