// Tankobon: your anime and manga library, MyAnimeList and Tankobon's commands, through `tankobon-query` (read-only
// JSON) and `tankobon://` links. Ctrl+Enter on a show opens the panel (Face.qml) on it. `~` alone lists Continue; `~mal …` searches MyAnimeList; `~>` lists commands.
// Without the prefix up to 3 library matches show, never as the Top Hit. Logic: tankobon.js. Design:
// docs/superpowers/specs/2026-12-06-tankobon-design.md.
import QtQuick
import Quickshell
import "../../core"
import "tankobon.js" as T

ProviderBase {
    id: tk
    // $TANKOBON_QUERY points at another build (or a fake, for testing).
    readonly property string bin: Quickshell.env("TANKOBON_QUERY") || (api ? api.home + "/.local/bin/tankobon-query" : "tankobon-query")
    readonly property string opener: (manifest && manifest.dir ? manifest.dir : ".") + "/open.sh"
    property var cache: ({})          // queryKey → rows, so going back to a query shows its last answer at once
    property var pendingMode: null

    function search(term, prefixed) {
        const q = T.mode(term, prefixed)
        const key = queryKey
        if (q.mode === "none") { job.cancel(); publish(key, []); return }
        if (q.mode === "commands") { job.cancel(); publish(key, T.commandRows(q.text)); return }
        const argv = T.argv(bin, q)
        if (!argv) {
            job.cancel()
            publish(key, q.mode === "mal" ? [{ id: "tankobon:mal-hint", title: "Search MyAnimeList", glyph: "",
                                               subtitle: "Type a title after “mal” (“mal manga …” for manga)",
                                               route: "", keepOpen: true, noTop: true, score: 0.5 }] : [])
            return
        }
        if (cache[key]) publish(key, cache[key])
        pendingMode = q
        job.limit = q.mode === "mal" ? 8 : 3   // MyAnimeList goes over the network
        if (q.mode === "mal") { malWait.argv = argv; malWait.key = key; malWait.restart() }   // MAL: after typing pauses
        else { malWait.stop(); job.request(key, argv) }
    }

    function rowsFor(key, q, out) {
        const res = T.parse(out)
        const prefixed = key.charAt(0) === "\u0001"   // ProviderBase.queryKey marks the prefixed mode
        if (res.error) return T.errorRows(res, prefixed)
        if (q.mode === "continue") return withPanel(T.continueRows(res))
        if (q.mode === "mal") return T.malRows(res, q.kind)
        return withPanel(T.searchRows(res, q.text, prefixed))
    }
    // Show rows stay open on activate so Ctrl+Enter can unfold the panel on that show (Face.qml); `~` alone also
    // lists the panel itself.
    function withPanel(rows) {
        const out = rows.map(r => r.itemId === undefined ? r : Object.assign({}, r, { keepOpen: true }))
        if (queryKey.charAt(0) === "\u0001" && !queryKey.slice(1).trim())
            out.push({ id: "tankobon:panel", title: "Open the Tankobon panel", subtitle: "Library, episodes, calendar",
                       glyph: "", face: "tankobon", noTop: true, score: 0.05 })
        return out
    }

    function activate(item, mods) {
        const ctrl = !!(mods && mods.ctrl)
        if (item.itemId !== undefined) {
            if (ctrl) { api.openFace("tankobon", (item.kind === "anime" ? "anime:" : "manga:") + item.itemId); return }
            if (item.route) api.run([opener, item.route])
            api.close()
            return
        }
        if (ctrl && item.url) { api.openUrl(item.url); return }
        const route = ctrl && item.ctrlRoute ? item.ctrlRoute : item.route
        if (route) api.run([opener, route])
    }

    Timer {
        id: malWait
        interval: 250
        property var argv: null
        property string key: ""
        onTriggered: if (argv) job.request(key, argv)
    }
    LatestJob {
        id: job
        limit: 3
        onResult: (key, output) => {
            if (key !== tk.queryKey || !tk.pendingMode) return
            const rows = tk.rowsFor(key, tk.pendingMode, output)
            const next = Object.assign({}, tk.cache)
            next[key] = rows
            tk.cache = next
            tk.publish(key, rows)
        }
    }

    // ---- details for the preview: `tankobon-query detail <kind> <id>`, fetched once per show ----
    property var details: ({})        // "kind:id" → the detail item, or { error }
    property string detailWant: ""
    function detail(kind, id) {
        const k = kind + ":" + id
        if (details[k] !== undefined) return details[k]
        if (detailWant !== k) { detailWant = k; detailJob.request(k, [bin, "detail", kind, String(id)]) }
        return null
    }
    LatestJob {
        id: detailJob
        limit: 3
        onResult: (k, output) => {
            const res = T.parse(output)
            const next = Object.assign({}, tk.details)
            next[k] = res.error ? { error: res.error } : (res.item || {})
            tk.details = next
        }
    }
}
