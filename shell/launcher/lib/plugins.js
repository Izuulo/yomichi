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
        prefixFace: obj.face === true && obj.prefixFace === true,   // the bare prefix opens Face.qml instead of a list
        bar: obj.bar === true,        // Bar.qml: paints around the search field while its prefix is typed
        dock: obj.dock === true,      // Dock.qml: a strip under the results while no face is open (it hides itself when unpinned)
        icon: obj.icon ? String(obj.icon) : "",
        glyph: obj.glyph ? String(obj.glyph) : "",
        faceTitle: obj.faceTitle ? String(obj.faceTitle) : name,
        hint: obj.hint ? String(obj.hint) : "",
        sections: sections(obj.sections),
    }
    return { ok: errors.length === 0, errors: errors, manifest: manifest }
}

function prefixMap(manifests) {
    const map = {}
    for (const m of manifests) if (m.prefix && !(m.prefix in map)) map[m.prefix] = m.id
    return map
}

// The face to open when the bar goes from empty to exactly a prefix whose plugin has "prefixFace", else "".
function prefixFace(manifests, before, text) {
    if (before !== "" || text.length !== 1) return ""
    const m = manifests.find(x => x.prefix === text && x.prefixFace)
    return m ? m.id : ""
}

const FACE_MIN = 0.5

// A face's searchable parts ("sections" in plugin.json): { title: "Appearance/Fonts", arg: "fonts", glyph?, keywords? }.
// Each shows as "<name>/<title>" and opens the face with `arg`. Entries without a title or arg are dropped.
function sections(list) {
    if (!Array.isArray(list)) return []
    const out = []
    for (const x of list) {
        if (!x || typeof x !== "object" || !x.title || !x.arg) continue
        out.push({ title: String(x.title), arg: String(x.arg), glyph: x.glyph ? String(x.glyph) : "",
                   keywords: Array.isArray(x.keywords) ? x.keywords.map(String) : [] })
    }
    return out
}

// "Open <face>" results for faces whose title or keywords match what was typed.
function faceResults(manifests, term) {
    const out = []
    if (!term || term.length < 2) return out
    for (const m of manifests) {
        if (!m.face) continue
        let s = 0
        for (const k of [m.faceTitle].concat(m.keywords)) s = Math.max(s, Match.score(term, k))
        if (s >= FACE_MIN)   // substring or better; weak subsequence hits ("pr" -> power) don't count
            out.push({ id: "face:" + m.id, title: m.faceTitle, subtitle: "Open", icon: m.icon, glyph: m.glyph, face: m.id, score: s })
        const secs = m.sections || []
        for (let i = 0; i < secs.length; i++) {
            const sec = secs[i]
            const path = m.name + "/" + sec.title
            // A part of the title ("fonts") or a keyword ("browser"); deeper sections a little under their parent.
            let t = 0
            for (const k of sec.title.split("/").concat(sec.keywords)) t = Math.max(t, Match.score(term, k))
            t *= 0.95 - 0.02 * (sec.title.split("/").length - 1)
            // Or the path ("settings", "settings/we"): then they list in their own order, under the face.
            const p = Math.min(Match.score(term, path), 0.9) - 0.002 * i
            if (p > t) t = p
            if (t < FACE_MIN) continue
            out.push({ id: "face:" + m.id + ":" + sec.arg, title: path, subtitle: "Open in " + m.name,
                       icon: sec.glyph ? "" : m.icon, glyph: sec.glyph || m.glyph, face: m.id, faceArg: sec.arg, score: t })
        }
    }
    return out
}

// The manifests not turned off in Settings (settings.plugins.disabled).
function enabledOnly(manifests, disabled) {
    const off = Array.isArray(disabled) ? disabled : []
    return (manifests || []).filter(m => off.indexOf(m.id) < 0)
}
