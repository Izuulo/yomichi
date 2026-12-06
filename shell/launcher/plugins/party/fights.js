.pragma library
// Pokémon party: the fights file (party-fights.json, party-test-fights.json for the test save). Turn logs stay out of
// the save, which is copied for backups: { id: { id, t, kind: "wild"|"gym", route, a, b, winner, turns } }. The
// newest KEEP.wild wild fights and KEEP.gym gym fights are kept. Losing the file loses only replays.
// See docs/specs/2026-12-06-party-battles-design.md.

var KEEP = { wild: 50, gym: 20 }

function valid(f) {
    return f && typeof f === "object" && typeof f.id === "string" && typeof f.t === "number"
        && (f.kind === "wild" || f.kind === "gym") && Array.isArray(f.turns) && f.a && f.b
}

// The file's text -> the map; anything unreadable gives {}.
function parse(text) {
    let raw
    try { raw = JSON.parse(text || "{}") } catch (e) { return {} }
    const out = {}
    if (!raw || typeof raw !== "object" || Array.isArray(raw)) return out
    for (const k in raw) if (valid(raw[k]) && raw[k].id === k) out[k] = raw[k]
    return out
}

// `map` with the fights in `list` added, trimmed to the newest KEEP of each kind. A new map; the input stays.
function add(map, list) {
    const all = []
    for (const k in map || {}) all.push(map[k])
    for (const f of list || []) if (valid(f)) all.push(f)
    all.sort(function (x, y) { return y.t - x.t || (x.id < y.id ? 1 : -1) })
    const out = {}, n = { wild: 0, gym: 0 }
    for (const f of all) {
        if (out[f.id] || n[f.kind] >= KEEP[f.kind]) continue
        n[f.kind]++
        out[f.id] = f
    }
    return out
}

function get(map, id) { return map && map.hasOwnProperty(id) ? map[id] : null }
