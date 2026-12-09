// Mission Control for Hyprland. Daemon: `qs -c overview -d` (started by hyprland.lua).
// Toggle:  Super+Tab (Hyprland global shortcut quickshell:overview), or
//          qs -c overview ipc call overview toggle / ~/.config/hypr/scripts/overview.sh (also cold-starts it)
//
// Every monitor gets: a strip of its desktops along the top (live thumbnails, + to add, hover x to remove)
// and the windows of its current desktop spread out below (click = focus, drag onto a desktop = move there).
// Desktops = linked workspace pairs (e.g. 1-5 on one monitor <-> 6-10 on the other; which monitor has which comes
// from Hyprland's workspace rules). How many exist is owned by hyprland.lua
// (spaces_add / spaces_remove, count in ~/.cache/hypr-spaces).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

ShellRoot {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string wallpaper: "file://" + home + "/.cache/hypr-wallpaper-current"
    readonly property int link: 5      // most desktops per monitor (LINK in hyprland.lua)
    // monitor -> offset of its desktops (offset+1 .. offset+spaces): the lowest numbered workspace Hyprland's
    // rules bind to it, minus 1. A monitor without numbered rules has offset 0. Same as menubar's lib/screens.js.
    property var offsets: ({})
    Process {
        id: rules
        command: ["hyprctl", "workspacerules", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const out = {}
                    for (const r of JSON.parse(text)) {
                        if (!r || !r.monitor || !/^\d+$/.test(String(r.workspaceString))) continue
                        const off = parseInt(r.workspaceString) - 1
                        if (!(r.monitor in out) || off < out[r.monitor]) out[r.monitor] = off
                    }
                    root.offsets = out
                } catch (e) {}
            }
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if ((ev.name === "configreloaded" || ev.name === "monitoraddedv2" || ev.name === "monitorremovedv2") && !rules.running) rules.running = true
        }
    }

    property bool open: false
    property int spaces: 5
    // bumped on every open so thumbnails re-capture
    property int openSerial: 0
    // workspaces unlinked (Super+K)? hyprland.lua pokes `ipc call linkbar refresh` when it toggles
    property bool unlinked: false
    Process {
        id: linkCheck
        command: ["test", "-e", root.home + "/.cache/hypr-workspaces-unlinked"]
        onExited: code => root.unlinked = code === 0
    }
    Component.onCompleted: { linkCheck.running = true; rules.running = true }
    IpcHandler {
        target: "linkbar"
        function refresh(): void { linkCheck.running = true }
    }

    function offsetFor(monitorName) { return offsets[monitorName] || 0 }

    // ---- colours: same matugen palette as the lock screen ----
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
    FileView {
        id: spacesFile
        path: root.home + "/.cache/hypr-spaces"
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
        onLoaded: { const n = parseInt(text()); if (n >= 1 && n <= root.link) root.spaces = n }
    }

    // ---- talking to Hyprland (Lua config) ----
    function hypr(lua) { Quickshell.execDetached(["hyprctl", "dispatch", lua]) }
    function hyprRepl(lua) { Quickshell.execDetached(["hyprctl", "repl", lua]) }

    function focusWindow(address) {
        hypr('hl.dsp.focus({ window = "address:' + address + '" })')
        close()
    }
    function moveWindow(address, wsId) {
        hypr('hl.dsp.window.move({ workspace = ' + wsId + ', window = "address:' + address + '", follow = false })')
        refreshSoon.restart()
    }
    function closeWindow(address) {
        hypr('hl.dsp.window.close({ window = "address:' + address + '" })')
        refreshSoon.restart()
    }
    function gotoWorkspace(wsId, andClose) {
        hypr('hl.dsp.focus({ workspace = ' + wsId + ' })')
        if (andClose) close()
        else refreshSoon.restart()
    }
    function swapWindows(a, b) {   // reorder: the two windows trade places in the tiling layout
        hypr('hl.dsp.window.swap({ window = "address:' + a + '", other = "address:' + b + '" })')
        refreshSoon.restart()
    }
    // a window swap that was dropped but Hyprland hasn't reported back yet: { a, b, aSlot, bSlot, aIdx, bIdx }.
    // The two thumbs hold their swapped spots from the moment of the drop, so they don't bounce back to the
    // old spots and then animate again when the new order arrives. Spread clears it once the order has changed.
    property var pendingSwap: null
    Timer { id: pendingTimeout; interval: 1500; onTriggered: root.pendingSwap = null }
    function holdSwap(info) { pendingSwap = info; pendingTimeout.restart() }
    function swapDesktops(a, b, monitorName) {   // a, b = desktop numbers 1..spaces
        hyprRepl('return spaces_swap(' + a + ', ' + b + ', "' + monitorName + '")'); refreshSoon.restart()
    }
    // drag-reorder: desktop `from` goes to position `to`, the ones between shift by one (hyprland.lua spaces_move).
    // reorderHold keeps the strip drawn in the new order until the refreshed contents arrive, so nothing bounces.
    property var reorderHold: null        // { from, to, mon }
    Timer { id: reorderHoldEnd; interval: 420; onTriggered: root.reorderHold = null }
    function moveDesktop(from, to, monitorName) {
        reorderHold = { from: from, to: to, mon: monitorName }; reorderHoldEnd.restart()
        hyprRepl('return spaces_move(' + from + ', ' + to + ', "' + monitorName + '")'); refreshSoon.restart()
    }

    // ---- dragging, shared by every monitor's overlay ----
    // Wayland keeps sending the pointer to the surface where the drag started, even over the other monitor,
    // so the source reports global (layout) coordinates here and every overlay hit-tests its own targets.
    property string dragKind: ""          // "" | "window" | "desktop"
    property var dragData: null           // window: { address, wsId, mon, appId }   desktop: { num, mon }
    property real dragX: -1e9
    property real dragY: -1e9
    signal dropped(string kind, var data, real gx, real gy)
    function dragMove(kind, data, gx, gy) { dragKind = kind; dragData = data; dragX = gx; dragY = gy }
    function dragEnd() {
        const k = dragKind, d = dragData, x = dragX, y = dragY
        dragKind = ""; dragData = null; dragX = -1e9; dragY = -1e9
        dropResult = ""
        if (k !== "") dropped(k, d, x, y)
        return dropResult     // what the drop did: "" (nothing, spring back) | "move" | "swap"
    }
    property string dropResult: ""

    function addSpace() { hyprRepl("return spaces_add()"); refreshSoon.restart() }
    function removeSpace(n) { hyprRepl("return spaces_remove(" + n + ")"); refreshSoon.restart() }

    function refresh() {
        Hyprland.refreshMonitors()
        Hyprland.refreshWorkspaces()
        Hyprland.refreshToplevels()
        spacesFile.reload()
    }
    Timer {
        id: refreshSoon; interval: 120
        onTriggered: {
            if (closing.running) { restart(); return }   // never rebuild the thumbnails mid-close (= twitch)
            root.refresh(); if (root.open) root.openSerial++
        }
    }
    // the close animation's length (+ margin); data refreshes wait until it's done
    Timer { id: closing; interval: 260 }

    function show() { if (open) return; closing.stop(); refresh(); openSerial++; open = true }
    function close() { if (!open) return; dragKind = ""; dragData = null; closing.restart(); open = false }

    // Keep geometry fresh while open (windows move, close, open)
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            const n = event.name
            if (n === "openwindow" || n === "closewindow" || n === "movewindow" || n === "movewindowv2"
                || n === "changefloatingmode" || n === "fullscreen" || n === "workspace" || n === "workspacev2"
                || n === "createworkspace" || n === "destroyworkspace")
                refreshSoon.restart()
        }
    }

    // Super+Tab: hyprland.lua binds hl.dsp.global("quickshell:overview") straight to this (no process spawn)
    GlobalShortcut {
        appid: "quickshell"
        name: "overview"
        description: "Toggle Mission Control"
        onPressed: { if (root.open) root.close(); else root.show() }
    }

    IpcHandler {
        target: "overview"
        function toggle(): void { if (root.open) root.close(); else root.show() }
        function open(): void { root.show() }
        function close(): void { root.close() }
    }

    // edge bounce for Ctrl+Super+Left/Right at the first/last workspace (see EdgeBounce.qml)
    Variants {
        id: bounces
        model: Quickshell.screens
        EdgeBounce {
            required property var modelData
            screen: modelData
        }
    }
    IpcHandler {
        target: "bounce"
        function nudge(monitor: string, dir: int): void {
            for (const b of bounces.instances) if (b.screen.name === monitor) b.run(dir)
        }
    }

    // workspace pill while unlinked, on every monitor whose desktops don't start at 1 (the second of a linked pair)
    Variants {
        model: Quickshell.screens.filter(s => root.offsetFor(s.name) > 0)
        LinkBar {
            required property var modelData
            screen: modelData
            ov: root
        }
    }

    Variants {
        model: Quickshell.screens
        OverviewWindow {
            required property var modelData
            screen: modelData
            ov: root
        }
    }
}
