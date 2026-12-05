.pragma library
.import "match.js" as Match
// plugin.json handling. See README.md for the fields.

function normalize(dir, obj) {
    if (!obj || typeof obj !== "object") return { ok: false, errors: ["plugin.json is not an object"], manifest: null }
    const errors = []
    const id = String(obj.id || "")
    if (!/^[a-z][a-z0-9-]*$/.test(id)) errors.push("id must be lowercase letters, digits and dashes: " + JSON.stringify(id))
    const prefix = obj.prefix ? String(obj.prefix) : ""
    if (prefix.length > 1) errors.push("prefix must be one character")
    const name = obj.name ? String(obj.name) : id
    const manifest = {
        id: id, dir: dir, name: name,
        section: obj.section ? String(obj.section) : name,
        prefix: prefix,
        keywords: Array.isArray(obj.keywords) ? obj.keywords.map(String) : [],
        order: typeof obj.order === "number" ? obj.order : 50,
        weight: typeof obj.weight === "number" ? obj.weight : 1,
        provider: obj.provider !== false,
        preview: obj.preview === true,
        face: obj.face === true,
        icon: obj.icon ? String(obj.icon) : "",
        glyph: obj.glyph ? String(obj.glyph) : "",
        faceTitle: obj.faceTitle ? String(obj.faceTitle) : name,
        hint: obj.hint ? String(obj.hint) : "",
    }
    return { ok: errors.length === 0, errors: errors, manifest: manifest }
}

function prefixMap(manifests) {
    const map = {}
    for (const m of manifests) if (m.prefix && !(m.prefix in map)) map[m.prefix] = m.id
    return map
}

const FACE_MIN = 0.5

// "Open <face>" results for faces whose title or keywords match what was typed.
function faceResults(manifests, term) {
    const out = []
    if (!term || term.length < 2) return out
    for (const m of manifests) {
        if (!m.face) continue
        let s = 0
        for (const k of [m.faceTitle].concat(m.keywords)) s = Math.max(s, Match.score(term, k))
        if (s < FACE_MIN) continue   // substring or better; weak subsequence hits ("pr" -> power) don't count
        out.push({ id: "face:" + m.id, title: m.faceTitle, subtitle: "Open", icon: m.icon, glyph: m.glyph, face: m.id, score: s })
    }
    return out
}

// The manifests not turned off in Settings (settings.plugins.disabled).
function enabledOnly(manifests, disabled) {
    const off = Array.isArray(disabled) ? disabled : []
    return (manifests || []).filter(m => off.indexOf(m.id) < 0)
}
