.pragma library
.import "../../lib/match.js" as Match
// Pure logic for the Tankobon plugin: what the typed text asks for, the `tankobon-query` call, and its JSON turned
// into result rows. No Qt here: tested with node (tests/tankobon.test.mjs).
// The JSON shapes are Tankobon's M208 spec (docs/superpowers/specs/2026-12-06-m208-spotlight-links-and-query-design.md
// in the Tankobon repo); the plugin's design is docs/superpowers/specs/2026-12-06-tankobon-design.md here.

const GLYPH_ANIME = String.fromCodePoint(0xF0FCE)   // nf-md-television_play
const GLYPH_BOOK = String.fromCodePoint(0xF00BE)    // nf-md-book_open_page_variant
const GLYPH_MAL = String.fromCodePoint(0xF0349)     // nf-md-magnify
const GLYPH_CMD = String.fromCodePoint(0xF0B33)     // nf-md-console_line
const GLYPH_WARN = String.fromCodePoint(0xF0026)    // nf-md-alert

// What the text asks for. Prefixed ("~…"): "" → Continue, ">…" → commands, "mal …" / "m …" → MyAnimeList
// ("mal manga …" for manga), anything else → library search. Without the prefix: library search only, from 3 characters.
function mode(term, prefixed) {
    const t = (term || "").trim()
    if (!prefixed) return t.length >= 3 && t[0] !== ">" ? { mode: "search", text: t, limit: 3 } : { mode: "none" }
    if (!t) return { mode: "continue", text: "" }
    if (t[0] === ">") return { mode: "commands", text: t.slice(1).trim() }
    const m = /^(mal|m)(?:\s+|$)(.*)$/i.exec(t)
    if (m) {
        const k = /^(anime|manga)(?:\s+|$)(.*)$/i.exec(m[2])
        return k ? { mode: "mal", kind: k[1].toLowerCase(), text: k[2].trim() }
                 : { mode: "mal", kind: "anime", text: m[2].trim() }
    }
    return { mode: "search", text: t, limit: 8 }
}

// The tankobon-query argv for a mode, or null when nothing needs to run.
function argv(bin, q) {
    switch (q.mode) {
    case "search": return [bin, "search", q.text, "--limit", String(q.limit)]
    case "continue": return [bin, "continue", "--limit", "6"]
    case "mal": return q.text ? [bin, "mal", q.kind, q.text, "--limit", "8"] : null
    default: return null
    }
}

// stdout → the JSON object, or { error: { kind, message } }. Empty or non-JSON output means the tool didn't run.
function parse(out) {
    const s = (out || "").trim()
    let v = null
    try { v = JSON.parse(s) } catch (e) { v = null }
    if (!v || typeof v !== "object") return { error: { kind: "missing", message: "" } }
    if (v.error) return { error: { kind: String(v.error.kind || ""), message: String(v.error.message || "") } }
    if (v.v !== 1) return { error: { kind: "version", message: "" } }
    return v
}

function pageRoute(item) {
    return "tankobon://" + (item.kind === "anime" ? "anime" : "series") + "/" + item.id
}

// "frieren s2e3" → "frieren": the show's name, for scoring against titles (Tankobon resolves the episode itself).
function nameOnly(text) {
    const t = (text || "").trim()
    const s = t.replace(/\s+(s\d+\s*e\d+|season\s*\d+\s*(ep|episode)?\.?\s*\d+|(ep|episode|e)\.?\s*\d+|(ch|chapter)\.?\s*\d+(\.\d+)?|(vol|volume|v)\.?\s*\d+|\d+(\.\d+)?)$/i, "")
    return s || t
}

function kindWord(kind) { return kind === "anime" ? "Anime" : kind === "novel" ? "Novel" : "Manga" }

function itemRow(it, score) {
    const parts = []
    if (it.onServer) parts.push("On server")
    parts.push(kindWord(it.kind))
    if (it.next && it.next.label) parts.push("Next: " + it.next.label)
    else if (it.progress && it.progress.total) parts.push(it.progress.done + " / " + it.progress.total)
    const page = pageRoute(it)
    return {
        id: "tankobon:" + it.kind + ":" + it.id, title: it.title || "", subtitle: parts.join(" · "),
        icon: it.cover || "", glyph: it.kind === "anime" ? GLYPH_ANIME : GLYPH_BOOK,
        kind: it.kind, itemId: it.id, alt: it.subtitle || "",
        route: page, ctrlRoute: it.next && it.next.route ? it.next.route : page, score: score
    }
}

// Library search. Tankobon ranks the items; the score here decides where the section's rows sit among Spotlight's
// others. Without the prefix: at most 3 rows, never the Top Hit, and only real matches of the name (≥ 0.5).
function searchRows(res, term, prefixed) {
    if (!res || res.error) return []
    const name = nameOnly(term)
    const items = Array.isArray(res.items) ? res.items : []
    let rows = items.map((it, i) => {
        const s = Match.best(name, [it.title, it.subtitle])
        // An alias hit (no match on the shown names) keeps Tankobon's order, under the real matches.
        return itemRow(it, prefixed ? Math.max(s, 0.5) - i * 0.001 : s - i * 0.001)
    })
    if (!prefixed) rows = rows.filter(r => r.score >= 0.5).slice(0, 3).map(r => Object.assign(r, { noTop: true }))
    const tg = res.target
    if (tg && tg.route && (prefixed || rows.length)) {
        if (!prefixed) rows = rows.slice(0, 2)   // still 3 rows in all
        const show = items.find(it => it.id === tg.seriesId && (it.kind === "anime") === (tg.seriesKind === "anime"))
        rows.unshift({
            id: "tankobon:target:" + tg.route, title: tg.label || "", subtitle: show ? show.title : "",
            icon: show && show.cover ? show.cover : "", glyph: tg.kind === "episode" ? GLYPH_ANIME : GLYPH_BOOK,
            kind: tg.seriesKind, itemId: tg.seriesId,
            route: tg.route, ctrlRoute: pageRoute({ kind: tg.seriesKind, id: tg.seriesId }),
            score: prefixed ? 1 : Math.max.apply(null, rows.map(r => r.score)) + 0.01, noTop: !prefixed
        })
    }
    if (prefixed && name) rows.push({
        id: "tankobon:mal-search", title: "Search MyAnimeList for “" + name + "”", subtitle: "Opens in Tankobon",
        glyph: GLYPH_MAL, route: "tankobon://mal/search?kind=anime&q=" + encodeURIComponent(name),
        ctrlRoute: "", score: 0.01, noTop: true
    })
    return rows
}

// The bare prefix: Continue Watching, then Continue Reading. Enter resumes, Ctrl+Enter opens the page.
function continueRows(res) {
    if (!res || res.error) return []
    const out = []
    const add = (list, verb) => {
        for (const it of Array.isArray(list) ? list : []) {
            const r = itemRow(it, 0.9 - out.length * 0.01)
            r.subtitle = (it.onServer ? "On server · " : "") + verb + (it.next && it.next.label ? " · " + it.next.label : "")
            const page = r.route
            r.route = it.next && it.next.route ? it.next.route : page
            r.ctrlRoute = page
            out.push(r)
        }
    }
    add(res.watching, "Continue watching")
    add(res.reading, "Continue reading")
    return out
}

// MyAnimeList's media_type as it comes from the API ("tv", "light_novel") → what a person reads.
const MAL_TYPES = { tv: "TV", ova: "OVA", ona: "ONA", movie: "Movie", special: "Special", tv_special: "TV Special",
                    music: "Music", cm: "CM", pv: "PV", manga: "Manga", novel: "Novel", light_novel: "Light novel",
                    one_shot: "One-shot", doujinshi: "Doujinshi", manhwa: "Manhwa", manhua: "Manhua", oel: "OEL" }
function malType(t) {
    const s = String(t || "")
    if (!s) return ""
    const known = MAL_TYPES[s.toLowerCase()]
    if (known) return known
    const words = s.replace(/_/g, " ")
    return s === s.toLowerCase() ? words.charAt(0).toUpperCase() + words.slice(1) : words
}

function malRows(res, kind) {
    if (!res || res.error) return []
    const items = Array.isArray(res.items) ? res.items : []
    return items.map((it, i) => {
        const parts = []
        if (it.type) parts.push(malType(it.type))
        if (it.year) parts.push(String(it.year))
        if (typeof it.score === "number") parts.push("★ " + it.score.toFixed(1))
        if (it.inLibrary) parts.push("In library")
        if (it.offline) parts.push("Offline")
        const pic = typeof it.picture === "string" ? it.picture : ""
        return {
            id: "tankobon:mal:" + kind + ":" + it.malId, title: it.title || "", subtitle: parts.join(" · "),
            icon: pic.charAt(0) === "/" ? pic : "", picture: pic, glyph: GLYPH_MAL, malId: it.malId, malKind: kind,
            alt: it.subtitle || "", inLibrary: it.inLibrary || null,
            route: "tankobon://mal/" + kind + "/" + it.malId, url: "https://myanimelist.net/" + kind + "/" + it.malId,
            score: 0.9 - i * 0.01
        }
    })
}

// Tankobon's own commands (`tankobon://go/…`, `tankobon://run/…`), in the in-app box's order.
const COMMANDS = [
    ["Sync now", "run/sync-now", "refresh synchronise synchronize"],
    ["Check for updates", "run/check-updates", "update upgrade version"],
    ["Home", "go/home", "start continue"],
    ["Anime library", "go/library/anime", "shows watch"],
    ["Manga library", "go/library/manga", "read books"],
    ["MyAnimeList", "go/mal", "mal lists discover"],
    ["Downloads", "go/downloads", "torrents getting"],
    ["Stats", "go/stats", "statistics activity time watched"],
    ["Bookmarks", "go/bookmarks", "favorites favourites starred"],
    ["Settings", "go/settings", "preferences options config"],
    ["Settings: Appearance", "go/settings/appearance", "theme dark light title language"],
    ["Settings: Reading", "go/settings/reading", "reader credit pages"],
    ["Settings: Anime", "go/settings/anime", "player skip intro credits"],
    ["Settings: Online details", "go/settings/online-details", "anilist metadata local only"],
    ["Settings: MyAnimeList", "go/settings/myanimelist", "mal sign in client id"],
    ["Settings: Sync", "go/settings/sync", "devices sync"],
    ["Settings: Devices", "go/settings/devices", "pairing pair iphone ipad"],
    ["Settings: Downloads", "go/settings/downloads", "storage folder"],
    ["Settings: Watched folders", "go/settings/watched-folders", "folders import"],
    ["Settings: Backup", "go/settings/backup", "backups export restore"],
    ["Settings: Updates", "go/settings/updates", "version upgrade"]
]

function commandRows(text) {
    const q = (text || "").trim()
    const out = []
    for (let i = 0; i < COMMANDS.length; i++) {
        const c = COMMANDS[i]
        const s = q ? Match.best(q, [c[0], c[0].replace(/^Settings: /, ""), c[2]]) : 0.9 - i * 0.001
        if (s < (q ? 0.5 : 0)) continue
        out.push({ id: "tankobon:cmd:" + c[1], title: c[0], subtitle: "Tankobon", glyph: GLYPH_CMD,
                   route: "tankobon://" + c[1], ctrlRoute: "", score: q ? s - i * 0.0001 : s })
    }
    return out.sort((a, b) => b.score - a.score)
}

// A failed query is one quiet row, and only with the prefix: plain searches never nag.
function errorRows(res, prefixed) {
    if (!prefixed || !res || !res.error) return []
    const e = res.error
    const title = e.kind === "missing" ? "Install Tankobon's query tool (tankobon-query)"
        : e.kind === "version" ? "tankobon-query is a different version: reinstall Tankobon"
        : e.kind === "mal-not-set-up" ? "MyAnimeList isn't set up in Tankobon"
        : e.message || "Tankobon couldn't answer"
    const sub = e.kind === "missing" ? "scripts/install-linux.sh desktop in the Tankobon repo"
        : e.kind === "mal-not-set-up" ? "Enter opens Settings › MyAnimeList in Tankobon"
        : e.message && e.message !== title ? e.message : ""
    const fix = e.kind === "mal-not-set-up" ? "tankobon://go/settings/myanimelist" : ""
    return [{ id: "tankobon:error", title: title, subtitle: sub, glyph: GLYPH_WARN, route: fix, ctrlRoute: "",
              keepOpen: !fix, noTop: true, score: 0.3 }]
}
