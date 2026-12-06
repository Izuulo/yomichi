.pragma library
.import "tankobon.js" as T
// Pure logic for the Tankobon panel (Face.qml): the tabs' tankobon-query calls, their answers as list rows, a show's
// contents as a folding tree, the show's actions and the hero's facts. No Qt: tested with node (tests/panel.test.mjs).
// JSON shapes: docs/superpowers/specs/2026-12-06-tankobon-panel-design.md §2 (Tankobon M209).

const TABS = [
    { id: "continue", title: "Continue" },
    { id: "anime", title: "Anime" },
    { id: "manga", title: "Manga" },
    { id: "recent", title: "Recent" },
    { id: "calendar", title: "Calendar" }
]

function tabCalls(bin, tab) {
    switch (tab) {
    case "continue": return [[bin, "continue", "--limit", "30"]]
    case "anime": case "manga": return [[bin, "library", tab, "--sort", "activity", "--limit", "300"]]
    case "recent": return [[bin, "library", "anime", "--sort", "recent", "--limit", "30"],
                           [bin, "library", "manga", "--sort", "recent", "--limit", "30"]]
    case "calendar": return [[bin, "calendar", "--days", "7"]]
    default: return []
    }
}

// The query's kind → what `detail`/`contents` take.
function detailKind(kind) { return kind === "anime" ? "anime" : "series" }

function showRow(it, note) {
    return {
        key: it.kind + ":" + it.id, kind: it.kind, id: it.id, detailKind: detailKind(it.kind),
        title: it.title || "", alt: it.subtitle || "", cover: it.cover || "", selectable: true,
        note: note !== undefined ? note : it.next && it.next.label ? it.next.label
            : it.progress && it.progress.total ? it.progress.done + " / " + it.progress.total : "",
        next: it.next && it.next.route ? it.next.route : ""
    }
}

function pad(n) { return (n < 10 ? "0" : "") + n }
const DAYS = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
function ymd(d) { return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()) }

// "2026-12-06" → "Today", "Tomorrow", or "Tue 8 Dec", against `now` (Unix seconds) in local time.
function dayTitle(date, now) {
    const today = new Date(now * 1000)
    const tomorrow = new Date(today.getFullYear(), today.getMonth(), today.getDate() + 1)
    if (date === ymd(today)) return "Today"
    if (date === ymd(tomorrow)) return "Tomorrow"
    const p = String(date).split("-").map(Number)
    const d = new Date(p[0], p[1] - 1, p[2])
    return isNaN(d.getTime()) ? String(date) : DAYS[d.getDay()] + " " + d.getDate() + " " + MONTHS[d.getMonth()]
}

// One tab's answers (parsed JSON, one per tabCalls call) → rows for the list. Calendar rows carry day headers.
function listRows(tab, answers, now) {
    const ok = (answers || []).filter(a => a && !a.error)
    if (!ok.length) return []
    if (tab === "continue") {
        const a = ok[0]
        return [].concat(a.watching || [], a.reading || []).map(it => showRow(it))
    }
    if (tab === "calendar") {
        const out = []
        for (const day of ok[0].days || []) {
            const items = Array.isArray(day.items) ? day.items : []
            if (!items.length) continue
            out.push({ key: "day:" + day.date, header: true, title: dayTitle(day.date, now), selectable: false })
            for (const it of items) {
                const t = new Date(it.at * 1000)
                const bits = []
                if (it.episode) bits.push("E" + it.episode)
                bits.push(pad(t.getHours()) + ":" + pad(t.getMinutes()))
                if (it.autoGet) bits.push("auto-get")
                const r = showRow(it.show || {}, bits.join(" · "))
                r.key = "cal:" + it.at + ":" + r.key
                out.push(r)
            }
        }
        return out
    }
    let items = []
    for (const a of ok) items = items.concat(Array.isArray(a.items) ? a.items : [])
    if (tab === "recent") items = items.slice().sort((x, y) => (y.addedAt || 0) - (x.addedAt || 0))
    return items.map(it => showRow(it))
}

// ---- a show's contents as a tree ----

function clock(secs) {
    const s = Math.max(0, Math.round(secs))
    const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60)
    return (h ? h + ":" + pad(m) : String(m)) + ":" + pad(s % 60)
}

function epNote(e) {
    const bits = []
    if (e.missing) bits.push("missing")
    else if (e.state === "in_progress" && e.positionSecs > 0 && e.durationSecs) bits.push(clock(e.durationSecs - e.positionSecs) + " left")
    else if (e.durationSecs) bits.push(clock(e.durationSecs))
    if (e.server) bits.push("server")
    return bits.join(" · ")
}

function chNote(c) {
    const bits = []
    if (c.missing) bits.push("missing")
    else if (c.state === "in_progress" && c.lastPage > 0 && c.pageCount) bits.push("p. " + c.lastPage + " / " + c.pageCount)
    else if (c.pageCount) bits.push(c.pageCount + " p.")
    if (c.server) bits.push("server")
    return bits.join(" · ")
}

function isDone(state) { return state === "watched" || state === "read" }

// The groups of a `contents` answer: [{ key, label, done, total, route, items: [leaf…] }].
function groups(c) {
    const out = []
    if (!c || c.error) return out
    const leaf = (x, note) => ({ key: "i:" + x.id, label: x.label || "", title: x.title || "", note: note,
                                 state: x.state || "", route: x.route || "", missing: !!x.missing, selectable: true })
    if (Array.isArray(c.seasons) || Array.isArray(c.extras)) {
        const add = (key, label, eps) => {
            const list = Array.isArray(eps) ? eps : []
            const next = list.find(e => !isDone(e.state) && !e.missing) || list[0]
            out.push({ key: key, label: label, done: list.filter(e => isDone(e.state)).length, total: list.length,
                       route: next ? next.route || "" : "", items: list.map(e => leaf(e, epNote(e))) })
        }
        for (const s of c.seasons || []) add("s" + s.season, s.label || "Season " + s.season, s.episodes)
        if (Array.isArray(c.extras) && c.extras.length) add("extras", "Extras", c.extras)
    } else {
        for (const v of c.volumes || [])
            out.push({ key: "v" + v.volume, label: v.label || "Vol. " + v.volume, done: v.readCount || 0,
                       total: v.chapterCount || 0, route: v.route || "", inProgress: !!v.inProgress,
                       items: (v.chapters || []).map(ch => leaf(ch, chNote(ch))) })
        if (Array.isArray(c.loose) && c.loose.length) {
            const l = c.loose
            const next = l.find(ch => !isDone(ch.state)) || l[0]
            out.push({ key: "loose", label: "Chapters", done: l.filter(ch => isDone(ch.state)).length, total: l.length,
                       route: next.route || "", items: l.map(ch => leaf(ch, chNote(ch))) })
        }
    }
    return out
}

// Which groups start open: the one you're in the middle of, else the first not finished, else the only one.
function defaultOpen(c) {
    const gs = groups(c)
    const open = {}
    if (!gs.length) return open
    let g = gs.find(x => x.inProgress || x.items.some(i => i.state === "in_progress"))
    if (!g && gs.length === 1) g = gs[0]
    if (!g) g = gs.find(x => x.done < x.total) || null
    if (g) open[g.key] = true
    return open
}

function toggle(open, key) {
    const next = Object.assign({}, open)
    if (next[key]) delete next[key]
    else next[key] = true
    return next
}

// The tree flattened into rows: a group row, then its items when open.
function treeRows(c, open) {
    const out = []
    for (const g of groups(c)) {
        const isOpen = !!(open && open[g.key])
        out.push({ key: "g:" + g.key, group: g.key, label: g.label, title: "", note: g.done + " / " + g.total,
                   open: isOpen, route: g.route, selectable: true, done: g.total > 0 && g.done === g.total })
        if (isOpen) for (const it of g.items) out.push(Object.assign({ depth: 1 }, it))
    }
    return out
}

// ---- the show ----

function pageRoute(show) { return "tankobon://" + (show.kind === "anime" ? "anime" : "series") + "/" + show.id }

// The chips under the hero: resume, the page, Get (opens Tankobon's Get sheet: nothing downloads from here), the
// folder (this machine's, else the server's file manager in Tankobon), MyAnimeList.
function actions(show, d) {
    const out = []
    const anime = show.kind === "anime"
    if (d && d.next && d.next.route) out.push({ id: "next", title: (anime ? "Play " : "Read ") + d.next.label, route: d.next.route })
    out.push({ id: "page", title: "Show page", route: pageRoute(show) })
    out.push({ id: "get", title: "Get…", route: "tankobon://get/" + (anime ? "anime" : "series") + "/" + show.id })
    const folders = d && Array.isArray(d.folders) ? d.folders : []
    const here = folders.filter(f => f && f.here && f.path)
    if (here.length) here.forEach((f, i) => out.push({ id: "folder" + i, title: here.length > 1 ? "Folder: " + f.name : "Folder", path: f.path }))
    else if (folders.length) out.push({ id: "server-folder", title: "Server folder", route: "tankobon://go/server" })
    if (d && d.malId) out.push({ id: "mal", title: "MyAnimeList", url: "https://myanimelist.net/" + (anime ? "anime" : "manga") + "/" + d.malId })
    return out
}

function until(at, now) {
    const s = at - now
    if (s <= 0) return "now"
    const h = Math.floor(s / 3600), dd = Math.floor(h / 24)
    return dd >= 1 ? "in " + dd + (dd === 1 ? " day" : " days") : h >= 1 ? "in " + h + " h" : "in " + Math.max(1, Math.round(s / 60)) + " min"
}

function facts(d, now) {
    if (!d) return ""
    const bits = []
    if (typeof d.score === "number") bits.push("★ " + d.score.toFixed(2))
    if (d.myStatus) bits.push(String(d.myStatus).replace(/_/g, " "))
    if (typeof d.myScore === "number" && d.myScore > 0) bits.push("your " + d.myScore)
    if (d.airing && d.airing.at) bits.push((d.airing.episode ? "E" + d.airing.episode : "Next") + " " + until(d.airing.at, now))
    return bits.join(" · ")
}

function fileUrl(p) { return p ? (p.charAt(0) === "/" ? "file://" + p : p) : "" }
function heroArt(d) { return d ? fileUrl(d.backdrop || d.banner || "") || fileUrl(d.coverLarge || d.cover || "") : "" }

// The face's arg: "anime:-42" opens on that show, a tab id opens that tab.
function parseArg(arg) {
    const s = String(arg || "").trim()
    if (!s) return null
    if (TABS.some(t => t.id === s)) return { tab: s }
    const m = /^(anime|manga|novel|series):(-?\d+)$/.exec(s)
    return m ? { kind: m[1] === "series" ? "manga" : m[1], id: Number(m[2]) } : null
}

// The next selectable row from i in direction d (wrapping), or -1.
function step(rows, i, d) {
    const n = rows ? rows.length : 0
    for (let k = 1; k <= n; k++) {
        const j = (((i + d * k) % n) + n) % n
        if (i < 0 && d > 0 && k === 1) { const f = rows.findIndex(r => r.selectable); return f }
        if (rows[j].selectable) return j
    }
    return -1
}

// ---- the panel's search: one box for everything ----

// Searching (text typed in the bar) → list rows under section headers: Go to (an episode/chapter/volume target),
// Library, Commands, MyAnimeList. `search` and `mal` are parsed answers (or null while they run).
function searchList(text, search, mal, malKind) {
    const t = (text || "").trim()
    if (!t) return []
    const out = []
    const section = (title, rows) => {
        if (!rows.length) return
        out.push({ key: "sec:" + title, header: true, title: title, selectable: false })
        for (const r of rows) out.push(r)
    }
    const ok = search && !search.error
    const tg = ok && search.target && search.target.route ? search.target : null
    if (tg) section("Go to", [{ key: "target:" + tg.route, title: tg.label || "", note: "", route: tg.route, selectable: true,
                               show: { kind: tg.seriesKind === "anime" ? "anime" : "manga", id: tg.seriesId } }])
    section("Library", ok && Array.isArray(search.items) ? search.items.map(it => showRow(it)) : [])
    section("Commands", T.commandRows(t).slice(0, 4).map(c => ({ key: c.id, title: c.title, note: "Tankobon",
                                                                  route: c.route, selectable: true })))
    section("MyAnimeList", mal && !mal.error ? T.malRows(mal, malKind || "anime").map(r => ({
        key: r.id, title: r.title, note: r.subtitle, route: r.route, url: r.url, selectable: true })) : [])
    if (search && search.error && !out.length)
        section("Tankobon", T.errorRows(search, true).map(r => ({ key: r.id, title: r.title, note: r.subtitle,
                                                                 route: r.route, selectable: !!r.route })))
    return out
}

// Whether to ask MyAnimeList too: "mal …" always, otherwise once the library has fewer than 3 matches.
function wantsMal(text, search) {
    const t = (text || "").trim()
    if (/^(mal|m)(\s|$)/i.test(t)) return true
    if (t.length < 3 || !search || search.error) return false
    return !Array.isArray(search.items) || search.items.length < 3
}
