// Open windows on every desktop. Enter focuses the window (Hyprland switches to its workspace).
import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../../core"
import "../../lib/match.js" as Match

ProviderBase {
    id: wins
    // Hyprland's window list fills in shortly after startup (and as windows come and go); redo the current search.
    Connections {
        target: Hyprland.toplevels
        function onValuesChanged() { if (wins.prefixed || wins.term !== "") wins.search(wins.term, wins.prefixed) }
    }
    function search(term, prefixed) {
        Hyprland.refreshToplevels()
        const out = []
        for (const t of Hyprland.toplevels.values) {
            const o = t.lastIpcObject || {}
            const cls = o.class || ""
            const title = t.title || cls
            if (!t.address || !title) continue
            const s = term ? Match.best(term, [title, cls]) : 0.5
            if (s <= 0) continue
            const app = cls ? DesktopEntries.heuristicLookup(cls) : null
            const address = "0x" + String(t.address).replace(/^0x/, "")
            const ws = t.workspace ? t.workspace.name : "?"
            out.push({ id: "win:" + address, address: address, title: title,
                       subtitle: (app ? app.name : cls) + " · desktop " + ws,
                       icon: app ? app.icon : cls, glyph: String.fromCodePoint(0xF05B7), score: s })
        }
        publish(term, out)
    }
    function activate(item) { api.hypr('hl.dsp.focus({ window = "address:' + item.address + '" })') }
}
