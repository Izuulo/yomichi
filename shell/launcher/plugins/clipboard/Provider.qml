// Clipboard history (cliphist), only behind the # prefix: copied passwords must not show up in a normal search.
// Enter copies the entry back (no paste); Shift+Delete removes it (Bar.qml); the last row clears everything.
import QtQuick
import Quickshell.Io
import "../../core"
import "../../lib/clip.js" as Clip
import "../../lib/match.js" as Match

ProviderBase {
    id: clip
    readonly property string cacheDir: api.home + "/.cache/spotlight/clip"
    property var entries: []
    property string listedFor: ""      // queryKey the entries were listed for
    property bool armed: false         // "Clear clipboard history" was pressed once

    function search(term, prefixed) {
        if (!prefixed) { publish(queryKey, []); return }
        armed = false
        job.request(queryKey, ["cliphist", "list"])
    }
    LatestJob {
        id: job
        onResult: (key, output) => { clip.entries = Clip.parse(output); clip.listedFor = key; clip.render(key) }
    }
    function render(key) {
        if (key !== queryKey) return
        const out = []
        const n = entries.length
        // the core shows 50 rows behind a prefix: the newest 49 + the clear row; typing searches the whole history
        const max = term ? 50 : 49
        for (let i = 0; i < n && out.length < max; i++) {
            const e = entries[i]
            const r = Clip.row(e)
            const recency = 1e-4 * (n - i) / n
            const s = term ? Match.score(term, e.isImage ? "image " + e.mime : e.text) : 0.5
            if (s <= 0) continue
            out.push({ id: "clip:" + e.id, entry: e, title: r.title, subtitle: r.subtitle, icon: r.icon,
                       glyph: e.isImage ? "󰋩" : "󰅌", noTop: true, score: s + recency })
        }
        if (!term && n)
            out.push({ id: "clip:clear", clear: true, keepOpen: true, noTop: true, score: 1e-6,
                       title: armed ? "Press Enter again to clear" : "Clear clipboard history",
                       subtitle: n + " entries", icon: "edit-clear-history", glyph: "󰃢" })
        publish(key, out)
    }

    function activate(item) {
        if (item.clear) {
            if (!armed) { armed = true; render(queryKey); return }
            armed = false
            api.run(["sh", "-c", 'cliphist wipe; rm -rf -- "$1"', "sh", cacheDir])
            api.close()
            return
        }
        api.run(["sh", "-c", 'printf "%s" "$1" | cliphist decode | wl-copy', "sh", item.entry.line])
    }
    // Shift+Delete on a row (Bar.qml).
    function remove(item) {
        if (!item || !item.entry || delProc.running) return false
        delProc.command = ["sh", "-c", 'printf "%s" "$1" | cliphist delete', "sh", item.entry.line]
        delProc.running = true
        return true
    }
    Process {
        id: delProc
        onExited: clip.search(clip.term, clip.prefixed)
    }
}
