.pragma library
.import "tankobon.js" as T
// Pure logic for the Tankobon panel (Face.qml): the tabs' tankobon-query calls, their answers as list rows, a show's
// contents as a folding tree, the show's actions and the hero's facts. No Qt: tested with node (tests/panel.test.mjs).
// JSON shapes: docs/superpowers/specs/2026-12-06-tankobon-panel-design.md §2 (Tankobon M209).

const TABS = [
    { id: "continue", title: "Continue" },
    { id: "anime", title: "Anime" },
    { id: "manga", title: "Manga" },
    { id: "folders", title: "Folders" },
    { id: "recent", title: "Recent" },
    { id: "calendar", title: "Calendar" }
]

function tabCalls(bin, tab) {
    switch (tab) {
    case "continue": return [[bin, "continue", "--limit", "30"]]
    case "anime": case "manga": return [[bin, "library", tab, "--sort", "activity", "--limit", "300"]]
    case "folders": return [[bin, "folders", "anime"], [bin, "folders", "manga"]]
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
        next: it.next && it.next.route ? it.next.route : "",
        done: isComplete(it)
    }
}

// Watched or read to the end (Tankobon's done look: faded, a green tick).
function isComplete(it) {
    const p = it && it.progress
    return !!p && p.total > 0 && p.done >= p.total
}

// A library folder (Tankobon's M150 folders: labels, not folders on disk) as a list row.
function folderRow(f) {
    const n = f.count !== undefined ? f.count : (f.items || []).length
    return { key: "folder:" + f.id, folder: { id: f.id, name: f.name || "" }, title: f.name || "", selectable: true,
             covers: (f.covers || []).filter(x => x).slice(0, 4), note: n ? n + (n === 1 ? " show" : " shows") : "Empty" }
}

// `folders anime` and `folders manga` answer the same folders (same ids), each with only that kind's shows:
// one folder per id, its anime then its manga, in the order they first come.
function mergeFolders(answers) {
    const out = [], byId = {}
    for (const a of answers || []) {
        if (!a || a.error || !Array.isArray(a.folders)) continue
        for (const f of a.folders) {
            const items = f.items || []
            const n = f.count !== undefined ? f.count : items.length
            const m = byId[f.id]
            if (!m) { byId[f.id] = { id: f.id, name: f.name, count: n, covers: (f.covers || []).slice(), items: items.slice() }; out.push(byId[f.id]); continue }
            m.count += n
            m.covers = m.covers.concat(f.covers || [])
            m.items = m.items.concat(items)
        }
    }
    return out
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
// Folders: one list of folders, anime and manga together; `folder` (an id) lists that folder's shows.
function listRows(tab, answers, now, folder) {
    answers = answers || []
    if (tab === "folders") {
        const fs = mergeFolders(answers)
        if (folder !== undefined && folder !== null) {
            const f = fs.find(x => x.id === folder)
            if (!f) return []
            return [{ key: "back:" + f.id, header: true, back: true, title: f.name || "", selectable: false }]
                .concat(f.items.map(it => showRow(it)))
        }
        return fs.map(folderRow)
    }
    if (tab === "recent") {
        const newest = a => a && !a.error && Array.isArray(a.items)
            ? a.items.slice().sort((x, y) => (y.addedAt || 0) - (x.addedAt || 0)) : []
        return byKind(newest(answers[0]), newest(answers[1]))
    }
    const ok = answers.filter(a => a && !a.error)
    if (!ok.length) return []
    if (tab === "continue") return byKind(ok[0].watching || [], ok[0].reading || [])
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
    return items.map(it => showRow(it))
}

// Continue and Recent: the first SHORT anime under an "Anime" header, then the manga under "Manga"; an empty kind
// gets no header.
const SHORT = 5
function byKind(anime, manga) {
    const out = []
    const part = (id, title, items) => {
        if (!items.length) return
        out.push({ key: "sec:" + id, header: true, title: title, selectable: false })
        for (const it of items.slice(0, SHORT)) out.push(showRow(it))
    }
    part("anime", "Anime", anime)
    part("manga", "Manga", manga)
    return out
}

// ---- a show's contents as a tree ----

function clock(secs) {
    const s = Math.max(0, Math.round(secs))
    const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60)
    return (h ? h + ":" + pad(m) : String(m)) + ":" + pad(s % 60)
}

function isDone(state) { return state === "watched" || state === "read" }

// ---- manga: Tankobon's volume layout ----

const COLS = 3

function range(list) {
    const ns = list.map(x => x.number).filter(n => typeof n === "number")
    if (!ns.length) return ""
    const lo = Math.min.apply(null, ns), hi = Math.max.apply(null, ns)
    return lo === hi ? "Chapter " + lo : "Chapters " + lo + "–" + hi
}

function chapterCell(ch) {
    const done = isDone(ch.state)
    const note = ch.missing ? "Missing"
        : ch.state === "in_progress" && ch.lastPage > 0 && ch.pageCount ? "Page " + ch.lastPage + " of " + ch.pageCount
        : ch.pageCount ? ch.pageCount + " pages" : ""
    return { key: "i:" + ch.id, label: ch.label || "", title: ch.title || "", note: note, state: ch.state || "",
             done: done, missing: !!ch.missing, route: ch.route || "" }
}

// A `contents` answer for manga → { blocks, cells }. Leading fully read volumes (two or more) fold into one block
// unless `unfolded`; every other volume (and the loose chapters) is a block whose chapters sit in COLS columns.
// `cells` is every selectable thing in reading order; a block's `cells` are indexes into it.
function mangaLayout(c, unfolded) {
    const blocks = [], cells = []
    if (!c || c.error) return { blocks: blocks, cells: cells }
    const vols = Array.isArray(c.volumes) ? c.volumes : []
    let lead = 0
    while (lead < vols.length && vols[lead].chapterCount > 0 && vols[lead].readCount >= vols[lead].chapterCount) lead++
    const fold = !unfolded && lead >= 2
    if (fold) {
        const vs = vols.slice(0, lead)
        const chapters = vs.reduce((n, v) => n + (v.chapterCount || 0), 0)
        const nums = vs.map(v => v.volume)
        const b = { key: "folded", type: "folded", label: "Volumes " + nums[0] + "–" + nums[nums.length - 1],
                    note: lead + " volumes read · " + chapters + " chapters", covers: vs.map(v => v.cover).filter(x => x),
                    cells: [cells.length] }
        cells.push({ key: "folded", label: b.label, folded: true, done: true, block: 0, row: 0, col: 0, route: "" })
        blocks.push(b)
    }
    const add = (key, label, cover, list, route) => {
        const read = list.filter(ch => isDone(ch.state)).length
        const b = { key: key, type: "volume", label: label, cover: cover || "", route: route || "",
                    note: [range(list), read === 0 ? "Unread" : read + " of " + list.length + " read"].filter(x => x).join(" · "),
                    done: list.length > 0 && read === list.length, cells: [] }
        list.forEach((ch, i) => {
            const cell = chapterCell(ch)
            cell.block = blocks.length; cell.row = Math.floor(i / COLS); cell.col = i % COLS
            b.cells.push(cells.length)
            cells.push(cell)
        })
        blocks.push(b)
    }
    vols.forEach((v, i) => { if (!(fold && i < lead)) add("v" + v.volume, v.label || "Volume " + v.volume, v.cover, v.chapters || [], v.route) })
    if (Array.isArray(c.loose) && c.loose.length) add("loose", "Chapters", "", c.loose, "")
    return { blocks: blocks, cells: cells }
}

// Where the keys start in the grid: the chapter you're in, else the first unread, else the first.
function gridStart(L) {
    if (!L || !L.cells.length) return -1
    let i = L.cells.findIndex(x => x.state === "in_progress")
    if (i < 0) i = L.cells.findIndex(x => !x.done && !x.missing && !x.folded)
    return i < 0 ? 0 : i
}

// An arrow in the grid: left/right one cell (-1 past the first: back to the list), up/down one row (into the
// neighbouring block at the edges, column clamped). Stays put at the ends.
function gridMove(L, i, dir) {
    if (!L || !L.cells.length) return -1
    if (i < 0) return gridStart(L)
    if (dir === "left") return i - 1
    if (dir === "right") return Math.min(i + 1, L.cells.length - 1)
    const c = L.cells[i]
    const rowsOf = b => { const out = []; for (const k of L.blocks[b].cells) { const r = L.cells[k].row; (out[r] = out[r] || []).push(k) } return out }
    const d = dir === "down" ? 1 : -1
    let b = c.block, r = c.row + d
    let rows = rowsOf(b)
    if (r < 0 || r >= rows.length) {
        b += d
        while (b >= 0 && b < L.blocks.length && !L.blocks[b].cells.length) b += d
        if (b < 0 || b >= L.blocks.length) return i
        rows = rowsOf(b)
        r = d > 0 ? 0 : rows.length - 1
    }
    const row = rows[r]
    return row[Math.min(c.col, row.length - 1)]
}

// ---- anime: the seasons bar and its episodes ----

function seasonList(c) {
    const out = []
    if (!c || c.error) return out
    for (const s of c.seasons || []) out.push({ key: "s" + s.season, label: s.label || "Season " + s.season, eps: s.episodes || [] })
    if (Array.isArray(c.extras) && c.extras.length) out.push({ key: "extras", label: "Extras", eps: c.extras })
    return out
}

function seasonTabs(c) {
    return seasonList(c).map(s => ({ key: s.key, label: s.label, done: s.eps.length > 0 && s.eps.every(e => isDone(e.state)) }))
}

// The season you're in, else the first not finished, else the first.
function defaultSeason(c) {
    const ss = seasonList(c)
    if (!ss.length) return ""
    const s = ss.find(x => x.eps.some(e => e.state === "in_progress")) || ss.find(x => x.eps.some(e => !isDone(e.state) && !e.missing)) || ss[0]
    return s.key
}

function episodeRows(c, key) {
    const s = seasonList(c).find(x => x.key === key)
    if (!s) return []
    return s.eps.map(e => {
        const m = /^E(\d+(?:\.\d+)?)$/.exec(e.label || "")
        const note = e.missing ? "Missing"
            : e.state === "in_progress" && e.positionSecs > 0 && e.durationSecs ? clock(e.durationSecs - e.positionSecs) + " left"
            : e.durationSecs ? clock(e.durationSecs) : ""
        return { key: "i:" + e.id, label: m ? "Episode " + m[1] : e.label || "", title: e.title || "", note: note,
                 state: e.state || "", done: isDone(e.state), current: e.state === "in_progress", missing: !!e.missing,
                 thumb: e.thumb || "", route: e.route || "", selectable: true,
                 progress: e.state === "in_progress" && e.durationSecs ? Math.min(1, (e.positionSecs || 0) / e.durationSecs) : 0 }
    })
}

// Where the keys start in a season: the episode you're on, else the first unwatched, else the first.
function episodeStart(rows) {
    if (!rows || !rows.length) return -1
    let i = rows.findIndex(r => r.current)
    if (i < 0) i = rows.findIndex(r => !r.done && !r.missing)
    return i < 0 ? 0 : i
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

// ---- keywords: filter the whole library from the bar ----

const KEYWORDS = [
    { words: ["tv"], label: "TV", test: it => it.format === "tv" },
    { words: ["movie", "movies", "film"], label: "Movie", test: it => it.format === "movie" },
    { words: ["ova"], label: "OVA", test: it => it.format === "ova" },
    { words: ["ona"], label: "ONA", test: it => it.format === "ona" },
    { words: ["special", "specials"], label: "Special", test: it => it.format === "special" },
    { words: ["oneshot", "one-shot"], label: "One-shot", test: it => it.format === "oneshot" },
    { words: ["novel", "novels", "ln"], label: "Novel", test: it => it.format === "novel" || it.kind === "novel" },
    { words: ["anime"], label: "Anime", test: it => it.kind === "anime" },
    { words: ["manga"], label: "Manga", test: it => it.kind === "manga" || it.format === "manga" },
    { words: ["completed", "complete", "done"], label: "Completed", test: it => isComplete(it) },
    { words: ["watching", "reading"], label: "In progress", test: it => !!it.progress && it.progress.done > 0 && !isComplete(it) },
    { words: ["unstarted", "unwatched", "unread"], label: "Not started", test: it => !!it.progress && it.progress.total > 0 && !it.progress.done },
    { words: ["airing", "ongoing", "publishing"], label: "Airing", test: it => it.status === "airing" },
    { words: ["finished", "ended"], label: "Finished", test: it => it.status === "finished" },
    { words: ["upcoming"], label: "Upcoming", test: it => it.status === "upcoming" }
]

// The bar's text → { filters, words }: whole words naming a filter, and what's left to match titles with.
function keywords(text) {
    const filters = [], rest = []
    for (const w of String(text || "").trim().split(/\s+/).filter(x => x)) {
        const k = KEYWORDS.find(x => x.words.indexOf(w.toLowerCase()) >= 0)
        if (k && filters.indexOf(k) < 0) filters.push(k)
        else if (!k) rest.push(w)
    }
    return { filters: filters, words: rest.join(" ") }
}

function filterLibrary(items, k) {
    const words = k.words.toLowerCase().split(/\s+/).filter(x => x)
    return (items || []).filter(it => k.filters.every(f => f.test(it)) && words.every(w =>
        String(it.title || "").toLowerCase().indexOf(w) >= 0 || String(it.subtitle || "").toLowerCase().indexOf(w) >= 0))
}

// The filtered library as list rows under one header naming the filters.
function filteredList(items, k) {
    const head = { key: "sec:filters", header: true, selectable: false, title: k.filters.map(f => f.label).join(" · ") }
    return [head].concat(filterLibrary(items, k).map(it => showRow(it)))
}
