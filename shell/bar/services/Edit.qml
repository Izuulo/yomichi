// Bar edit mode ("bar settings" in Spotlight → `ipc call menubar edit`): which monitor it started on, the pill being
// dragged and where it would land, and an undo stack. Every change goes through apply() → Config.save.
// Bars register themselves (slotGeometry() for drop targets); the add panel registers its rectangle (drop = remove).
// See docs/specs/2026-12-06-bar-edit-mode-design.md.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../lib/edit.js" as E
import "../lib/settings.js" as Settings

Singleton {
    id: root
    property bool active: false
    property string origin: ""
    property var drag: null
    property var undoStack: []
    property var barItems: ({})
    property var panelRect: null
    property string lastSaved: ""
    readonly property var bars: Config.settings.bars

    function key(mon) { return Config.keyFor(mon) }

    function start(mon) {
        Ui.close()
        // the dev copy's overlay is only on Hypr.main, so its keyboard (Esc, Ctrl+Z) has to be there
        origin = mon || (Config.dev ? Hypr.main : Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : Hypr.main)
        undoStack = []
        drag = null
        lastSaved = JSON.stringify(bars)
        active = true
    }
    function done() { drag = null; active = false; undoStack = []; panelRect = null }

    function save(next) {
        const s = JSON.parse(JSON.stringify(Config.settings))
        s.bars = next
        const norm = Settings.normalize(s, Hypr.main)
        lastSaved = JSON.stringify(norm.bars)     // before save: settingsChanged fires inside it
        Config.save(norm)
    }
    function apply(next) {
        if (JSON.stringify(next) === JSON.stringify(bars)) return
        undoStack = undoStack.concat([JSON.parse(JSON.stringify(bars))]).slice(-50)
        save(next)
    }
    function undo() {
        if (!undoStack.length) return
        const prev = undoStack[undoStack.length - 1]
        undoStack = undoStack.slice(0, -1)
        save(prev)
    }
    // settings.json edited on disk while editing: the file wins and undo starts over
    Connections {
        target: Config
        function onSettingsChanged() {
            const now = JSON.stringify(Config.settings.bars)
            if (root.active && now !== root.lastSaved) { root.undoStack = []; root.lastSaved = now }
        }
    }

    // ---- registry ----
    function register(mon, item) { const o = Object.assign({}, barItems); o[mon] = item; barItems = o }
    function unregister(mon, item) {
        if (barItems[mon] !== item) return
        const o = Object.assign({}, barItems); delete o[mon]; barItems = o
    }
    function setPanel(rect) { panelRect = rect }

    // ---- dragging (gx, gy are global: the screen's x/y plus the screen-local position) ----
    function screenAt(gx, gy) {
        return Quickshell.screens.find(s => gx >= s.x && gx < s.x + s.width && gy >= s.y && gy < s.y + s.height) || null
    }
    function begin(id, from, w, gx, gy) {
        drag = { id: id, from: from, w: w, gx: gx, gy: gy, target: null }
        track(gx, gy)
    }
    function track(gx, gy) {
        if (!drag) return
        const s = screenAt(gx, gy)
        let t = null
        if (s) {
            const lx = gx - s.x, ly = gy - s.y
            const p = panelRect
            if (p && p.mon === s.name && lx >= p.x && lx < p.x + p.w && ly >= p.y && ly < p.y + p.h) {
                t = drag.from ? { kind: "panel" } : null
            } else if (ly < (Config.dev ? Config.barHeight * 2 : Config.barHeight) + 24) {   // dev copy: one bar down
                const b = barItems[s.name]
                if (b) {
                    const g = b.slotGeometry()
                    const d = E.dropIndex(g.slots, g.midX, lx)
                    t = { kind: "bar", mon: s.name, side: d.side, index: d.index }
                } else t = { kind: "new", mon: s.name }
            }
        }
        drag = Object.assign({}, drag, { gx: gx, gy: gy, target: t })
    }
    function cancel() { drag = null }
    function finish() {
        const d = drag
        drag = null
        if (!d || !d.target) return
        const t = d.target
        const from = d.from ? { mon: key(d.from.mon), side: d.from.side, index: d.from.index } : null
        if (t.kind === "panel") { if (from) apply(E.remove(bars, from.mon, from.side, from.index)); return }
        const to = t.kind === "bar" ? { mon: key(t.mon), side: t.side, index: t.index }
                                    : { mon: key(t.mon), side: "right", index: 0 }
        apply(from ? E.move(bars, from, to) : E.add(bars, to.mon, d.id, to.side, to.index))
    }

    // ---- one-click edits ----
    function plus(id) {
        const m = key(origin)
        const b = bars[m]
        apply(E.add(bars, m, id, "right", b ? b.right.length : 0))
    }
    function removeAt(mon, side, index) { apply(E.remove(bars, key(mon), side, index)) }
    function removeBar(mon) { apply(E.removeBar(bars, key(mon))) }
    // On: a monitor without a bar gets the default layout (E.newBar alone would give it an empty one). Off: the bar goes.
    function setBar(mon, on) {
        const k = key(mon)
        if (!on) { apply(E.removeBar(bars, k)); return }
        if (bars[k]) return
        const next = JSON.parse(JSON.stringify(bars))
        next[k] = Settings.layout()
        apply(next)
    }
}
