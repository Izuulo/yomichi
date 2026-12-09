.pragma library
.import "match.js" as Match
// Emoji picker data. emojis.txt has one entry per line: "<glyph> <name and keywords>".

function parse(text) {
    const out = []
    for (const line of String(text || "").split("\n")) {
        const l = line.trim()
        if (!l) continue
        const i = l.indexOf(" ")
        if (l.startsWith("nf-", i + 1)) continue   // emojis.txt also lists Nerd Font glyph names: noise in an emoji picker
        if (i < 0) out.push({ glyph: l, name: "" })
        else out.push({ glyph: l.slice(0, i), name: l.slice(i + 1).trim() })
    }
    return out
}

// The entry's title: the first words of the name (the rest are search keywords).
function title(e) {
    const w = e.name.split(" ")
    return w.length > 4 ? w.slice(0, 4).join(" ") : e.name
}

// A whole-word match is the best kind (the first word 0.99, a later one 0.95), then Match.score over the whole name.
function rate(t, name) {
    const q = t.toLowerCase()
    const words = name.toLowerCase().split(" ")
    const short = Math.min(name.length, 200) * 1e-4     // shorter names first among equals: "fire" before "fire extinguisher"
    if (words[0] === q) return 0.99 - short
    if (words.indexOf(q) >= 0) return 0.95 - short
    return Match.score(t, name) * 0.9
}

// Best matches for term, as [{ entry, score }] with score in (0, 1], at most max. Matching the name scores full,
// so "fire" finds "fire" before "firefighter"; an entry's own glyph also matches.
function search(entries, term, max) {
    const t = String(term || "").trim()
    if (!t) return []
    const hits = []
    for (const e of entries) {
        const s = e.glyph === t ? 1 : rate(t, e.name)
        if (s > 0) hits.push({ entry: e, score: s })
    }
    hits.sort((a, b) => b.score - a.score)
    return hits.slice(0, max || 50)
}

// emojis.txt lists punctuation and arrow symbols before the real emoji; the grid should open on the smileys, so
// everything from the first smiley on goes first and the symbols follow.
function order(entries) {
    const i = entries.findIndex(e => e.glyph === "😀")
    return i <= 0 ? entries : entries.slice(i).concat(entries.slice(0, i))
}
