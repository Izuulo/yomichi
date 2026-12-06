.pragma library
// Lookups over the cached Pokédex (~/.cache/yomichi/pokemon/dex.json, built by scripts/party-fetch.mjs):
// { "25": { name, types, genus, text, from, captureRate, legendary, mythical, evolves: [{ to, level, how }] } }.
.import "../../lib/match.js" as Match

// The series' usual type colours.
var TYPE_COLORS = {
    normal: "#A8A77A", fighting: "#C22E28", flying: "#A98FF3", poison: "#A33EA1", ground: "#E2BF65",
    rock: "#B6A136", bug: "#A6B91A", ghost: "#735797", steel: "#B7B7CE", fire: "#EE8130", water: "#6390F0",
    grass: "#7AC74C", electric: "#F7D02C", psychic: "#F95587", ice: "#8AC5D6", dragon: "#6F35FC",
    dark: "#705746", fairy: "#E08FAC"
}
// "fire" -> "fire"; "ele" -> "electric" (3+ letters that start exactly one type); anything else -> "".
function typeOf(term) {
    const q = String(term || "").trim().toLowerCase()
    if (TYPE_COLORS.hasOwnProperty(q)) return q
    if (q.length < 3) return ""
    const hits = Object.keys(TYPE_COLORS).filter(function (t) { return t.indexOf(q) === 0 })
    return hits.length === 1 ? hits[0] : ""
}
// Species of `type`, in Pokédex order.
function byType(dex, type, limit) {
    if (!type) return []
    return ids(dex).filter(function (id) { return dex[id].types.indexOf(type) >= 0 })
                   .slice(0, limit || 20).map(function (id) { return { id: id, score: 1 } })
}
function typeColor(t) { return TYPE_COLORS[t] || "#888888" }

function ids(dex) {
    return Object.keys(dex || {}).map(Number).filter(function (n) { return n > 0 }).sort(function (a, b) { return a - b })
}
function name(dex, id) { return dex && dex[id] ? dex[id].name : "#" + id }
function number(id) { return "#" + String(id).padStart(3, "0") }
function canJoin(dex, id) { return !!(dex && dex[id] && !dex[id].from) }
// True when the dex was built before catch rates, base stats or learnsets, or (when passed) moves.json is missing
// or empty: party-fetch.mjs tops it up.
function needsTopUp(dex, moves) {
    const keys = Object.keys(dex || {})
    if (!keys.length) return false
    if (moves !== undefined && !Object.keys(moves || {}).length) return true
    return keys.some(function (k) {
        return !dex[k] || typeof dex[k].captureRate !== "number" || !Array.isArray(dex[k].stats) || !Array.isArray(dex[k].learn)
    })
}

// Best matches for `term` by name, or the one Pokémon when it's a number ("25", "#025").
// joinable: only species that may join (first of their chain).
function search(dex, term, limit, joinable) {
    const q = String(term || "").trim()
    if (!q) return []
    const num = /^#?(\d+)$/.exec(q)
    if (num) {
        const id = Number(num[1])
        return dex && dex[id] && (!joinable || canJoin(dex, id)) ? [{ id: id, score: 1 }] : []
    }
    const out = []
    for (const id of ids(dex)) {
        if (joinable && !canJoin(dex, id)) continue
        const s = Match.score(q, dex[id].name)
        if (s > 0) out.push({ id: id, score: s })
    }
    out.sort(function (a, b) { return b.score - a.score || a.id - b.id })
    return out.slice(0, limit || 20)
}

// The first Pokémon of `id`'s chain.
function base(dex, id) {
    let n = id, guard = 0
    while (dex && dex[n] && dex[n].from && guard++ < 10) n = dex[n].from
    return n
}

// The chain as stages from the base: [[{ id, level, how }], [...], ...]. Branches share a stage.
function line(dex, id) {
    const stages = [[{ id: base(dex, id), level: 0, how: "" }]]
    for (let guard = 0; guard < 10; guard++) {
        const next = []
        for (const s of stages[stages.length - 1]) {
            const e = dex && dex[s.id]
            for (const v of (e && e.evolves) || []) next.push({ id: v.to, level: v.level, how: v.how })
        }
        if (!next.length) break
        stages.push(next)
    }
    return stages
}

// "Lv 16", or "Lv 30 (Thunder Stone)" for an evolution that doesn't go by level in the games.
function howText(step) {
    const lv = "Lv " + step.level
    const how = step.how || ""
    if (how === "level") return lv
    if (how === "friendship" || how === "trade") return lv + " (" + how + ")"
    if (!how || how === "level-up" || how === "other") return lv + " (special)"
    return lv + " (" + how.split("-").map(function (w) { return w.charAt(0).toUpperCase() + w.slice(1) }).join(" ") + ")"
}
