.pragma library
.import "keys.js" as Kb
.import "match.js" as Match
// The guide under the Spotlight panel (Ctrl+/): what to type and which keys do what.
// Pure: no Qt, no files. A group is { title, section: "face" | "spotlight" | "desktop", rows: [{ keys: [..], text }] }.
// Desktop keys come from the text of hyprland.lua and binds-shared.lua: `bind("KEYS", action)` lines under `-- ## Name` headers, described
// by their trailing `-- comment` or, without one, a readable form of the action.

const NAMES = {
    super: "Super", super_l: "Super", super_r: "Super", ctrl: "Ctrl", control: "Ctrl", alt: "Alt", shift: "Shift",
    space: "Space", return: "Enter", escape: "Esc", tab: "Tab", backspace: "Backspace", delete: "Del",
    minus: "−", equal: "=", period: ".", comma: ",", slash: "/", backslash: "\\",
    page_up: "PgUp", prior: "PgUp", page_down: "PgDn", next: "PgDn",
    left: "←", right: "→", up: "↑", down: "↓", print: "Print",
    "mouse:272": "Left drag", "mouse:273": "Right drag", mouse_down: "Wheel ↓", mouse_up: "Wheel ↑",
    xf86audioraisevolume: "Vol +", xf86audiolowervolume: "Vol −", xf86audiomute: "Mute",
    xf86audiomicmute: "Mic mute", xf86audioplay: "Play", xf86audiopause: "Pause", xf86audionext: "Next track",
    xf86audioprev: "Prev track", xf86monbrightnessup: "Bright +", xf86monbrightnessdown: "Bright −"
}
// What a loop variable in `"SUPER + " .. k` stands for.
const LOOP = { k: "1…0", i: "1…0", d: "Arrows", dir: "Arrows" }

function prettyKey(part) {
    const p = String(part).trim()
    const n = NAMES[p.toLowerCase()]
    if (n) return n
    return p.length === 1 ? p.toUpperCase() : p
}

// A Spotlight-style combo ("Ctrl+slash", "SUPER + Space") as chip texts; [] when unbound.
function comboKeys(combo) {
    const l = Kb.label(combo)
    return l === "None" ? [] : l.split("  ")
}

// The in-app keys (settings.keybinds.app), in the order the guide lists them.
const APP_ROWS = [
    { id: "next", text: "Next" }, { id: "prev", text: "Previous" },
    { id: "altRun", text: "Other way" }, { id: "nextTab", text: "Next tab" },
    { id: "prevTab", text: "Prev tab" }, { id: "guide", text: "This guide" }
]

function spotlightEntries(o) {
    const manifests = o.manifests || [], app = o.appKeys || {}, g = o.globalKeys || {}
    const prefixes = manifests.filter(m => m.prefix)
        .map(m => ({ keys: [m.prefix], text: m.hint || m.section || m.name }))
    const inside = []
    if (g.tap) inside.push({ keys: ["Super"], text: "Open (tap)" })
    const open = comboKeys(g.open)
    if (open.length) inside.push({ keys: open, text: "Open" })
    inside.push({ keys: ["↑", "↓"], text: "Move" }, { keys: ["Enter"], text: "Run" },
                { keys: ["Esc"], text: "Back, then close" })
    for (const r of APP_ROWS) {
        const k = comboKeys(app[r.id])
        if (k.length) inside.push({ keys: k, text: r.text })
    }
    const faces = manifests.filter(m => m.face && m.keywords && m.keywords.length)
        .map(m => ({ keys: [m.keywords[0]], text: m.faceTitle || m.name }))
    for (const s of o.shortcuts || []) faces.push({ keys: [s.keyword], text: s.name || s.keyword })
    return [
        { title: "Prefixes", section: "spotlight", rows: prefixes },
        { title: "In Spotlight", section: "spotlight", rows: inside },
        { title: "Faces & shortcuts", section: "spotlight", rows: faces }
    ].filter(x => x.rows.length)
}

// [code, comment] for a Lua line: the first `--` outside a string starts the comment.
function splitComment(s) {
    let q = ""
    for (let i = 0; i < s.length; i++) {
        const ch = s[i]
        if (q) { if (ch === "\\") i++; else if (ch === q) q = ""; continue }
        if (ch === '"' || ch === "'") q = ch
        else if (ch === "-" && s[i + 1] === "-") return [s.slice(0, i), s.slice(i + 2).trim()]
    }
    return [s, ""]
}

function words(s) { return s.replace(/_/g, " ").trim() }

// A readable form of a bind's action, for binds without a comment.
function actionText(a) {
    let m = a.match(/^hl\.dsp\.global\(\s*"([^"]*)"/)
    if (m) return words(m[1].split(":").pop())
    if (/^(exec|hl\.dsp\.exec_cmd)\(/.test(a)) {
        const lits = a.match(/"([^"]*)"/g)
        if (lits) {
            const w = lits[lits.length - 1].slice(1, -1).trim().split(/\s+/).slice(0, 2)
            w[0] = w[0].split("/").pop()
            return w.join(" ")
        }
        m = a.match(/^[\w.]+\(\s*(\w+)/)
        return m ? words(m[1]) : ""
    }
    m = a.match(/hl\.dsp\.(\w+)(?:\.(\w+))?\(/)
    if (m) return m[2] ? words(m[1]) + ": " + words(m[2]) : words(m[1])
    m = a.match(/^function\s*\(\s*\)\s*([\w.]+)\(/)
    if (m) return words(m[1].split(".").pop())
    m = a.match(/^(\w+)\s*[,)]/)
    return m ? words(m[1]) : ""
}

const BIND = /^\s*(?:hl\.)?bind\(\s*"([^"]*)"\s*(?:\.\.\s*(\w+)\s*)?,\s*(.*)$/
const HEADER = /^\s*--\s*##\s*(.+?)\s*$/

// `text` is one file's text or a list of them (hyprland.lua, binds-shared.lua, ...); each file starts under "Other".
function parseHyprBinds(text) {
    const groups = []
    let cur = null, title = "Other"
    const lines = []
    for (const t of Array.isArray(text) ? text : [text]) lines.push(...String(t || "").split("\n"), "-- ## Other")
    for (const line of lines) {
        const h = line.match(HEADER)
        if (h) { title = h[1]; cur = null; continue }
        const b = line.match(BIND)
        if (!b) continue
        const parts = splitComment(b[3])
        const keys = []
        for (const p of b[1].split("+")) {
            if (!p.trim()) continue
            const k = prettyKey(p)
            if (keys[keys.length - 1] !== k) keys.push(k)
        }
        if (b[2]) keys.push(LOOP[b[2]] || "…")
        const t = parts[1] || actionText(parts[0].trim())
        if (!keys.length || !t) continue
        if (!cur) {
            cur = groups.find(g => g.title === title)
            if (!cur) { cur = { title: title, section: "desktop", rows: [] }; groups.push(cur) }
        }
        if (!cur.rows.some(r => r.text === t && r.keys.join("+") === keys.join("+"))) cur.rows.push({ keys: keys, text: t })
    }
    return groups.filter(g => g.rows.length)
}

// Desktop rows whose keys an earlier row already shows (hyprland.lua's fallback Spotlight binds) are dropped.
function assemble(groups) {
    const seen = {}, out = []
    for (const g of groups) {
        const rows = g.rows.filter(r => !(g.section === "desktop" && seen[r.keys.join("+")]))
        for (const r of rows) seen[r.keys.join("+")] = true
        if (rows.length) out.push({ title: g.title, section: g.section, rows: rows })
    }
    return out
}

// Rows matching the query (text, keys, or the group's title at 0.8), best first; "" keeps everything.
function filter(groups, query) {
    const q = String(query || "").trim()
    if (!q) return groups
    const out = []
    for (const g of groups) {
        const gs = Match.score(q, g.title) * 0.8
        const rows = []
        for (const r of g.rows) {
            const s = Math.max(Match.score(q, r.text), Match.score(q, r.keys.join(" ")), gs)
            if (s >= 0.5) rows.push({ r: r, s: s })
        }
        rows.sort((a, b) => b.s - a.s)
        if (rows.length) out.push({ title: g.title, section: g.section, rows: rows.map(x => x.r) })
    }
    return out
}
