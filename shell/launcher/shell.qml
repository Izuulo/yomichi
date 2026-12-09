// Spotlight search: one search bar that results, previews and plugin "faces" unfold out of.
// Daemon: `qs -c spotlight -d -n` (hyprland.lua). Toggle: ~/.config/hypr/scripts/spotlight.sh
// IPC: qs -c spotlight ipc call spotlight toggle | show | hide | face <id> | faceWith <id> <arg> | back | setText <text> | dump
//      | guide (toggle the guide) | guideDump
// Testing without taking keyboard focus: SPOTLIGHT_NOFOCUS=1. Plugins: plugins/<id>/, see README.md.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "lib/query.js" as Query
import "lib/rank.js" as Rank
import "lib/plugins.js" as Plugins
import "lib/usage.js" as Usage
import "lib/settings.js" as Settings
import "lib/keys.js" as Kb
import "lib/browser.js" as Browser
import "lib/guide.js" as Guide

ShellRoot {
    id: root
    readonly property string home: Quickshell.env("HOME")
    readonly property string dir: Quickshell.shellDir
    readonly property bool noFocus: Quickshell.env("SPOTLIGHT_NOFOCUS") === "1"

    // ---- state ----
    property bool open: false
    property string screenName: ""
    property string text: ""
    property string face: ""
    property string faceArg: ""       // optional text handed to the face as its `arg` (e.g. Lumen's question)
    property var faceItem: null       // the open face; one with a `barHint` takes text from the bar (e.g. Lumen's follow-ups)
    property var view: ({ items: [], rows: [], top: -1 })
    property int selected: 0
    property string stickyId: ""      // the item the user moved to; kept across async updates
    readonly property var selectedItem: view.items.length ? view.items[Math.min(selected, view.items.length - 1)] : null

    // ---- colours: same matugen file as the lock screen and the overview ----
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

    // ---- frecency (~/.cache/spotlight/usage.json) ----
    property var usage: ({})
    FileView {
        id: usageFile
        path: root.home + "/.cache/spotlight/usage.json"
        printErrors: false
        onLoaded: { try { root.usage = JSON.parse(text()) } catch (e) { root.usage = {} } }
    }
    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", root.home + "/.cache/spotlight"])

    // ---- settings (~/.config/spotlight/settings.json, or $SPOTLIGHT_SETTINGS for tests; see lib/settings.js) ----
    readonly property string settingsPath: Quickshell.env("SPOTLIGHT_SETTINGS") || root.home + "/.config/spotlight/settings.json"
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
            // A half-edited file keeps the last good settings, so saving from the face can't wipe it to defaults.
            try { root.settings = Settings.normalize(JSON.parse(t)) }
            catch (e) { console.warn("spotlight: settings.json is not valid JSON, keeping the last good settings:", e) }
        }
    }
    function saveSettings(next) {
        settings = Settings.normalize(next)
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")"', "sh", root.settingsPath])
        settingsFile.setText(JSON.stringify(settings, null, 2) + "\n")
    }
    // Plugins turned off in Settings stay loaded; they just aren't asked, so turning one back on is instant.
    readonly property var live: Plugins.enabledOnly(manifests, settings.plugins.disabled)
    function enabled(id) { return live.some(m => m.id === id) }
    onSettingsChanged: if (open && face === "") search()

    // ---- the global key (Settings → Keybinds): ~/.config/hypr/spotlight-binds.lua, which hyprland.lua dofile()s ----
    // $SPOTLIGHT_HYPR_BINDS moves it (tests, dev daemons) and then Hyprland isn't reloaded.
    // yomichi's hypr folder: ~/.config/hypr, or what YOMICHI_HYPR says under another dots profile (Caelestia), whose
    // own ~/.config/hypr must not get our files. The shared keybinds (binds-shared.lua) load spotlight-binds.lua from it.
    readonly property string yomichiHypr: Quickshell.env("YOMICHI_HYPR") || root.home + "/.config/hypr"
    readonly property string hyprBindsPath: Quickshell.env("SPOTLIGHT_HYPR_BINDS") || root.yomichiHypr + "/spotlight-binds.lua"
    readonly property bool hyprReload: !Quickshell.env("SPOTLIGHT_HYPR_BINDS")
    readonly property string hyprBindsText: Kb.hyprBinds(settings.keybinds.global)
    property string hyprError: ""
    property var hyprBindList: []
    // Changes only when the global keys do, so startup with unchanged settings writes nothing. A change while a write
    // is running waits for it (hyprAgain) instead of killing it.
    property bool hyprAgain: false
    onHyprBindsTextChanged: hyprDebounce.restart()
    Timer {
        id: hyprDebounce
        interval: 150
        onTriggered: if (hyprProc.running) root.hyprAgain = true; else hyprProc.running = true
    }
    Process {
        id: hyprProc
        // $1 path, $2 text, $3 "1" = reload Hyprland. The file is replaced (atomically) only when it differs.
        command: ["sh", "-c", [
            'mkdir -p "$(dirname "$1")" || exit 1',
            '[ "$(cat "$1" 2>/dev/null)" = "$2" ] && exit 0',
            'printf "%s\\n" "$2" > "$1.tmp" && mv "$1.tmp" "$1" || exit 1',
            '[ "$3" = 1 ] || exit 0',
            'hyprctl reload >/dev/null'
        ].join("\n"), "sh", root.hyprBindsPath, root.hyprBindsText, root.hyprReload ? "1" : "0"]
        stderr: StdioCollector { id: hyprErr }
        onExited: code => {
            if (root.hyprAgain) { root.hyprAgain = false; hyprProc.running = true; return }
            root.hyprError = code === 0 ? "" : (hyprErr.text.trim() || "exit code " + code)
            if (code !== 0) console.warn("spotlight: couldn't write", root.hyprBindsPath + ":", root.hyprError)
            bindsProc.running = true
        }
    }
    Process {
        id: bindsProc
        command: ["hyprctl", "-j", "binds"]
        stdout: StdioCollector {
            onStreamFinished: { try { root.hyprBindList = JSON.parse(text) } catch (e) { root.hyprBindList = [] } }
        }
    }

    // ---- what plugins get (root.api; the id differs so `api: root.api` bindings can't bind to themselves) ----
    readonly property QtObject api: apiObj
    QtObject {
        id: apiObj
        readonly property string home: root.home
        readonly property var colors: root.colors
        // The text font (Settings → Appearance → Fonts). monoFont stays the monospaced Nerd Font: icon glyphs and code.
        readonly property string font: root.settings.appearance.font || monoFont
        readonly property string monoFont: "JetBrainsMono Nerd Font"
        readonly property real textScale: root.settings.appearance.textSize   // search bar and results
        readonly property var settings: root.settings
        readonly property var manifests: root.manifests
        // A plugin's own Provider (its face uses it to reach the state the provider owns); null when it has none.
        function provider(id) { return root.providers[id] || null }
        readonly property var selectedItem: root.selectedItem   // the highlighted row (a Bar.qml acting on it)
        function saveSettings(next) { root.saveSettings(next) }
        readonly property var hyprBindList: root.hyprBindList
        readonly property string hyprError: root.hyprError
        function refreshHyprBinds() { if (!bindsProc.running) bindsProc.running = true }
        function close() { root.hide() }
        function openFace(id, arg) { root.openFace(id, arg) }
        function closeFace() { root.closeFace() }
        function run(argv) { Quickshell.execDetached(argv) }
        // Opens a URL in the browser from Settings, here: a new tab in its window on this workspace, else a new window.
        function openUrl(url) { root.openUrl(url) }
        function copy(text) { Quickshell.execDetached(["wl-copy", "--", text]) }
        function hypr(lua) { Quickshell.execDetached(["hyprctl", "dispatch", lua]) }
        function usageBoost(key) { return Usage.boost(root.usage, key, Date.now()) }
        function bumpUsage(key) {
            root.usage = Usage.bump(root.usage, key, Date.now())
            usageFile.setText(JSON.stringify(root.usage))
        }
        function icon(name) {
            if (!name) return ""
            return name.startsWith("/") ? "file://" + name : Quickshell.iconPath(name, true)
        }
    }

    // ---- opening URLs on the current workspace (lib/browser.js) ----
    property var urlQueue: []
    function openUrl(url) {
        urlQueue = urlQueue.concat([url])
        if (!clientsProc.running) clientsProc.running = true
    }
    Process {
        id: clientsProc
        command: ["hyprctl", "-j", "clients"]
        stdout: StdioCollector {
            onStreamFinished: {
                let clients = []
                try { clients = JSON.parse(text) } catch (e) { console.warn("spotlight: hyprctl clients:", e) }
                const cmd = root.settings.web.browser
                const ws = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1
                const addr = Browser.windowOn(clients, ws, Browser.key(cmd))
                const urls = root.urlQueue
                root.urlQueue = []
                for (const u of urls) Quickshell.execDetached(["sh", "-c", Browser.script(cmd, u, addr)])
            }
        }
    }

    // ---- plugins: every plugins/*/plugin.json ----
    property var manifests: []
    property var providers: ({})
    readonly property var prefixes: Plugins.prefixMap(live)
    Process {
        running: true
        // A plugin linked into vendor/ (a repository of its own, such as vendor/tallgrass) loads from its vendor path, so its
        // own relative imports resolve; other links keep their plugins/<id> path.
        command: ["sh", "-c", 'for f in "$1"/plugins/*/plugin.json; do [ -e "$f" ] || continue; d=$(dirname "$f"); case "$(readlink "$d")" in *vendor/*) d=$(cd -P "${d%/*}" && cd "$(readlink "$d")" && pwd) ;; esac; printf "%s\\t" "$d"; tr -d "\\n" < "$f"; echo; done', "sh", root.dir]
        stdout: StdioCollector { onStreamFinished: root.loadPlugins(text) }
    }
    function loadPlugins(out) {
        const list = []
        for (const line of out.split("\n")) {
            const tab = line.indexOf("\t")
            if (tab < 0) continue
            const d = line.slice(0, tab)
            let obj = null
            try { obj = JSON.parse(line.slice(tab + 1)) } catch (e) { console.warn("spotlight: bad plugin.json in", d, e); continue }
            const r = Plugins.normalize(d, obj)
            if (!r.ok) { console.warn("spotlight: skipping", d, r.errors.join("; ")); continue }
            list.push(r.manifest)
        }
        const provs = {}
        for (const m of list) {
            if (!m.provider) continue
            const comp = Qt.createComponent("file://" + m.dir + "/Provider.qml")
            if (comp.status !== Component.Ready) { console.warn("spotlight:", m.id, comp.errorString()); continue }
            const p = comp.createObject(root, { pluginId: m.id, manifest: m, api: root.api })
            if (!p) { console.warn("spotlight:", m.id, "Provider.qml failed to construct"); continue }
            p.resultsChanged.connect(root.scheduleRebuild)
            provs[m.id] = p
        }
        manifests = list
        providers = provs
        console.info("spotlight: plugins", list.map(m => m.id).join(", "))
        search()
    }

    // ---- searching ----
    property var parsed: ({ plugin: "", prefix: "", term: "" })
    // Grey text after a bare prefix ("! Search or enter a URL"), from the plugin's "hint".
    readonly property string prefixHint: {
        if (!parsed.prefix || parsed.term !== "") return ""
        const m = manifestOf(parsed.plugin)
        return m ? m.hint : ""
    }
    // A bare prefix whose plugin asks for it ("prefixFace": `~` for Tankobon) opens the plugin's face; Esc lands on an
    // empty bar, not back on the prefix.
    property string lastText: ""
    onTextChanged: {
        const before = lastText
        lastText = text
        const pf = face ? "" : Plugins.prefixFace(manifests, before, text)
        if (pf) { openFace(pf); faceFrom = ""; return }
        search()
    }
    function search() {
        parsed = Query.parse(text, prefixes)
        stickyId = ""
        for (const id in providers) {
            const p = providers[id]
            const mine = parsed.plugin === id
            const active = root.enabled(id) && (parsed.plugin === "" || mine)
            const t = active ? parsed.term : ""
            p.term = t
            p.prefixed = mine
            // One plugin throwing must not stop the others, nor rebuild().
            try {
                if (active && (t !== "" || mine)) p.search(t, mine)
                else p.publish(t, [])
            } catch (e) {
                console.warn("spotlight: plugin", id, "search failed:", e)
                try { p.publish(t, []) } catch (e2) {}
            }
        }
        // Draw once per keystroke: wait (briefly) for the async providers (files, calc) to answer, so the
        // list doesn't show the instant results and then jump when the rest arrive.
        if (pending()) settle.restart()
        else { settle.stop(); rebuild() }
    }
    // True while some provider has not yet answered the current query.
    function pending() {
        for (const id in providers) if (providers[id].resultsFor !== providers[id].queryKey) return true
        return false
    }
    Timer { id: settle; interval: 150; onTriggered: root.rebuild() }   // a slow provider can't hold the list longer
    property bool dirty: false   // results changed since the last rebuild
    function scheduleRebuild() { dirty = true; Qt.callLater(root.rebuildWhenSettled) }
    function rebuildWhenSettled() {
        if (!dirty) return           // already drawn (e.g. sync results that search() itself rebuilt)
        if (settle.running) {
            if (pending()) return
            settle.stop()
        }
        rebuild()
    }
    // Enter during the settle window must act on the current query's list, not the previous one.
    function flush() { if (settle.running) { settle.stop(); rebuild() } }
    function rebuild() {
        dirty = false
        const groups = []
        for (const m of manifests) {
            const p = providers[m.id]
            if (!p || p.resultsFor !== p.queryKey || !Array.isArray(p.results) || !p.results.length) continue
            groups.push({ plugin: m.id, section: m.section, order: m.order, weight: m.weight, items: p.results })
        }
        if (parsed.plugin === "") {
            const faces = Plugins.faceResults(live, parsed.term)
            if (faces.length) groups.push({ plugin: "faces", section: "Panels", order: 15, weight: 1, items: faces })
        }
        // A prefix ("@", ">", "/", "=") means one plugin only: show all of its rows, not 5.
        view = Rank.merge(groups, { perSection: parsed.plugin === "" ? 5 : 50, minTop: 0.5 })
        const keep = stickyId ? view.items.findIndex(it => it.id === stickyId) : -1
        selected = keep >= 0 ? keep : 0
    }
    function move(d) {
        const n = view.items.length
        if (!n) return
        select((selected + d + n) % n)
    }
    function select(i) {
        if (i < 0 || i >= view.items.length) return
        selected = i
        stickyId = view.items[i].id
    }
    function activate(item, mods) {
        if (item === undefined) { flush(); item = selectedItem }
        if (!item) return
        const ctrl = !!(mods && mods.ctrl)
        if (item.face && !(ctrl && item.faceArg !== undefined)) { openFace(item.face, item.faceArg); return }
        const p = providers[item.plugin]
        if (!p) return
        try { p.activate(item, mods || {}) } catch (e) { console.warn("spotlight: plugin", item.plugin, "activate failed:", e) }
        if (!item.keepOpen) hide()
    }

    // ---- faces ----
    function manifestOf(id) { return manifests.find(m => m.id === id) || null }
    function faceUrl(id) { const m = manifestOf(id); return m && m.face ? "file://" + m.dir + "/Face.qml" : "" }
    // The plugin whose Bar.qml wraps the search field: its prefix is typed and no face is open.
    readonly property string prefixBar: {
        if (face || !parsed.prefix) return ""
        const m = manifestOf(parsed.plugin)
        return m && m.bar ? m.id : ""
    }
    function barUrl(id) { const m = manifestOf(id); return m && m.bar ? "file://" + m.dir + "/Bar.qml" : "" }
    function previewUrl(pluginId) { const m = manifestOf(pluginId); return m && m.preview ? "file://" + m.dir + "/Preview.qml" : "" }
    function openFace(id, arg) {
        if (!faceUrl(id)) { console.warn("spotlight: no face", id); return }
        if (!open) show()
        if (face === id) face = ""   // same face, new arg: reload it
        else faceFrom = text
        faceArg = arg === undefined || arg === null ? "" : String(arg)
        face = id
        text = ""     // the bar shows the face title
    }
    // Back (the arrow or Esc) lands where the face was opened from: `:` goes back to the party's `:` bar.
    property string faceFrom: ""
    function closeFace() { const back = face ? faceFrom : text; face = ""; faceArg = ""; faceFrom = ""; text = back }

    // ---- the guide (Ctrl+/): prefixes, Spotlight's keys, faces and the desktop keys, under the panel (lib/guide.js) ----
    property bool guide: false
    function toggleGuide() { if (open) guide = !guide }
    // Desktop keys: the profile's hyprland.lua, the keys every profile shares (binds-shared.lua) and, under Caelestia,
    // our hypr-user.lua. Groups with the same title merge (lib/guide.js).
    property string hyprText: ""
    property string hyprSharedText: ""
    property string hyprUserText: ""
    property bool hyprUnreadable: false
    FileView {
        path: root.home + "/.config/hypr/hyprland.lua"
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
        onLoaded: { root.hyprText = text(); root.hyprUnreadable = false }
        onLoadFailed: root.hyprUnreadable = true
    }
    FileView {
        path: root.yomichiHypr + "/binds-shared.lua"
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
        onLoaded: root.hyprSharedText = text()
        onLoadFailed: root.hyprSharedText = ""
    }
    FileView {
        path: root.home + "/.config/caelestia/hypr-user.lua"
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
        onLoaded: root.hyprUserText = text()
        onLoadFailed: root.hyprUserText = ""
    }
    readonly property var hyprGroups: Guide.parseHyprBinds([hyprText, hyprSharedText, hyprUserText])
    // A face's own keys (its `guideKeys`: [{ keys, text }]) come first. Inside a face the bar isn't typed in,
    // so the guide isn't filtered there.
    readonly property var guideGroups: {
        const fm = face ? manifestOf(face) : null
        const own = faceItem && Array.isArray(faceItem.guideKeys) && faceItem.guideKeys.length
            ? [{ title: fm ? fm.faceTitle : face, section: "face", rows: faceItem.guideKeys }] : []
        const all = Guide.assemble(own.concat(Guide.spotlightEntries({
            manifests: live, appKeys: settings.keybinds.app, globalKeys: settings.keybinds.global,
            shortcuts: settings.shortcuts
        }), hyprGroups))
        return face ? all : Guide.filter(all, text)
    }

    // ---- open / close ----
    function show() {
        if (open) return
        const fm = Hyprland.focusedMonitor
        screenName = fm ? fm.name : (Quickshell.screens.length ? Quickshell.screens[0].name : "")
        face = ""
        faceArg = ""
        text = ""
        guide = false
        open = true
    }
    function hide() { open = false; guide = false }
    // the monitor Spotlight is open on was unplugged: close, or `open` stays true with no window to show it
    Connections {
        target: Quickshell
        function onScreensChanged() { if (root.open && !Quickshell.screens.some(s => s.name === root.screenName)) root.hide() }
    }

    IpcHandler {
        target: "spotlight"
        function toggle(): void { if (root.open) root.hide(); else root.show() }
        function show(): void { root.show() }
        function hide(): void { root.hide() }
        function face(id: string): void { root.openFace(id) }
        function faceWith(id: string, arg: string): void { root.openFace(id, arg) }
        function back(): void { root.closeFace() }          // the back arrow
        function setText(text: string): void { root.text = text }
        function open(text: string): void { if (!root.open) root.show(); root.closeFace(); root.text = text }   // closeFace first: it restores its own text
        function guide(): void { root.toggleGuide() }
        function guideDump(): string {
            return JSON.stringify({ guide: root.guide, unreadable: root.hyprUnreadable, groups: root.guideGroups })
        }
        function dump(): string {
            const v = root.view
            return JSON.stringify({
                open: root.open, screen: root.screenName, look: root.settings.appearance,
                shortcuts: root.settings.shortcuts.length, keys: root.settings.keybinds, disabled: root.settings.plugins.disabled, face: root.face, selected: root.selected, hint: root.prefixHint,
                rows: v.rows.map(r => r.kind === "header" ? "# " + r.title : v.items[r.index].title)
            })
        }
    }

    // The backdrop: blur on -> the "backdrop" namespace (blurred by the Hyprland rule), else a plain dim, else none.
    Variants {
        model: root.settings.appearance.blur ? Quickshell.screens : []
        Backdrop {
            required property var modelData
            screen: modelData
            screenName: modelData?.name ?? ""
            sp: root
            ns: "quickshell-spotlight-backdrop"
        }
    }
    Variants {
        model: !root.settings.appearance.blur && root.settings.appearance.dim > 0 ? Quickshell.screens : []
        Backdrop {
            required property var modelData
            screen: modelData
            screenName: modelData?.name ?? ""
            sp: root
            ns: "quickshell-spotlight-dim"
        }
    }

    Variants {
        model: Quickshell.screens
        SpotlightWindow {
            required property var modelData
            screen: modelData
            screenName: modelData?.name ?? ""
            sp: root
            api: root.api
        }
    }
}
