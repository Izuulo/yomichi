.pragma library
.import "match.js" as Match
// Shortcut keywords ("gh" -> GitHub) turned into results. `shortcuts` come from the settings, already cleaned by
// settings.js normalize(): [{ keyword, name, type: "url" | "app" | "command", target, search? }].
// A result says what to do in `kind` (the type) and `run` (the URL, desktop entry id, or shell command).

function shellQuote(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }

// Puts text where {query} is: percent-encoded for URLs, single-quoted for shell commands.
function expand(template, text, kind) {
    const v = kind === "command" ? shellQuote(text) : encodeURIComponent(text)
    return String(template).split("{query}").join(v)
}

// The template a shortcut searches with ("gh tokio"), or "" if it can't search.
function searchTemplate(sc) {
    if (sc.type === "url") return sc.search || ""
    if (sc.type === "command" && sc.target.indexOf("{query}") >= 0) return sc.target
    return ""
}

function openRun(sc) {
    if (sc.type === "app") return sc.target.replace(/\.desktop$/, "")
    if (sc.type === "command") return expand(sc.target, "", "command")
    return sc.target
}

function item(sc, id, title, run, score) {
    return { id: id, key: "sc:" + sc.keyword, keyword: sc.keyword, kind: sc.type, run: run, title: title,
             subtitle: sc.keyword + "  ·  " + run, detail: "Keyword “" + sc.keyword + "”\n" + run, score: score }
}

function match(shortcuts, term) {
    const t = (term || "").trim()
    if (!t) return []
    const cut = t.search(/\s/)
    const word = (cut < 0 ? t : t.slice(0, cut)).toLowerCase()
    const rest = cut < 0 ? "" : t.slice(cut).trim()
    const out = []
    for (const sc of shortcuts || []) {
        if (word === sc.keyword) {
            if (!rest) { out.push(item(sc, "sc:" + sc.keyword, "Open " + sc.name, openRun(sc), 1)); continue }
            const tpl = searchTemplate(sc)
            if (tpl) out.push(item(sc, "sc:" + sc.keyword + ":search", "Search " + sc.name + " for “" + rest + "”",
                                   expand(tpl, rest, sc.type), 1))
            continue
        }
        let s = !rest && sc.keyword.startsWith(word) ? 0.6 : 0
        const n = Match.score(t, sc.name)
        if (n >= 0.5) s = Math.max(s, n * 0.8)
        if (s > 0) out.push(item(sc, "sc:" + sc.keyword, "Open " + sc.name, openRun(sc), s))
    }
    return out
}
