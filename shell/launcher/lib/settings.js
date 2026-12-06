.pragma library
.import "keys.js" as Kb
// Spotlight's settings (~/.config/spotlight/settings.json): defaults, cleaning a hand-edited file, and the checks
// behind the Settings face's shortcut form. Everything returns new plain objects; nothing here touches files.

function engines() {
    return [
        { name: "Brave Search", url: "https://search.brave.com/search?q={query}" },
        { name: "DuckDuckGo", url: "https://duckduckgo.com/?q={query}" },
        { name: "Google", url: "https://www.google.com/search?q={query}" },
        { name: "Kagi", url: "https://kagi.com/search?q={query}" }
    ]
}

function browsers() {
    return [{ name: "Brave", cmd: "brave" }, { name: "Firefox", cmd: "firefox" }, { name: "Chromium", cmd: "chromium" }]
}

function defaults() {
    return {
        appearance: { dim: 0.35, blur: false, panelOpacity: 0.86, position: "upper", font: "", textSize: 1 },
        web: { browser: "brave", engine: engines()[0].url },
        plugins: { disabled: [] },
        shortcuts: [],
        keybinds: {
            global: { tap: true, open: "SUPER + Space" },
            app: { next: "Ctrl+N", prev: "Ctrl+P", altRun: "Ctrl+Return", nextTab: "Ctrl+Tab", prevTab: "Ctrl+Shift+Tab", guide: "Ctrl+slash" }
        }
    }
}

const TYPES = ["url", "app", "command"]

function isObj(v) { return !!v && typeof v === "object" && !Array.isArray(v) }
function num(v, lo, hi, d) { return typeof v === "number" && isFinite(v) ? Math.min(hi, Math.max(lo, v)) : d }
function str(v) { return typeof v === "string" ? v.trim() : "" }
function validKeyword(k) { return /^[a-z0-9][a-z0-9._-]*$/.test(k) }

// One shortcut, cleaned; null when it can't be used. `search` is only for url shortcuts and needs {query}.
function cleanShortcut(s) {
    if (!isObj(s)) return null
    const keyword = str(s.keyword).toLowerCase()
    const type = str(s.type)
    const target = str(s.target)
    if (!validKeyword(keyword) || TYPES.indexOf(type) < 0 || !target) return null
    const out = { keyword: keyword, name: str(s.name) || keyword, type: type, target: target }
    const search = str(s.search)
    if (type === "url" && search.indexOf("{query}") >= 0) out.search = search
    return out
}

// The in-app actions, in the order duplicates are resolved (the later one loses) and the tab lists them.
const ACTIONS = ["next", "prev", "altRun", "nextTab", "prevTab", "guide"]

// "" (or blank) means unbound; anything invalid falls back to the default. Two actions on one combo: the later is unbound.
function cleanKeybinds(k) {
    const d = defaults().keybinds
    const o = isObj(k) ? k : {}
    const g = isObj(o.global) ? o.global : {}
    const a = isObj(o.app) ? o.app : {}
    const blank = v => typeof v === "string" && !v.trim()
    const open = blank(g.open) ? "" : Kb.validGlobal(g.open).ok ? Kb.formatHypr(Kb.parse(g.open)) : d.global.open
    const app = {}, used = []
    for (const id of ACTIONS) {
        let v = blank(a[id]) ? "" : Kb.validApp(a[id]).ok ? Kb.format(Kb.parse(a[id])) : d.app[id]
        if (v && used.indexOf(v) >= 0) v = ""
        if (v) used.push(v)
        app[id] = v
    }
    return { global: { tap: typeof g.tap === "boolean" ? g.tap : d.global.tap, open: open }, app: app }
}

function normalize(obj) {
    const d = defaults()
    const o = isObj(obj) ? obj : {}
    const a = isObj(o.appearance) ? o.appearance : {}
    const w = isObj(o.web) ? o.web : {}
    const p = isObj(o.plugins) ? o.plugins : {}
    const disabled = []
    for (const id of Array.isArray(p.disabled) ? p.disabled : [])
        if (typeof id === "string" && id && id !== "settings" && disabled.indexOf(id) < 0) disabled.push(id)
    const shortcuts = [], seen = []
    for (const s of Array.isArray(o.shortcuts) ? o.shortcuts : []) {
        const c = cleanShortcut(s)
        if (!c || seen.indexOf(c.keyword) >= 0) continue
        seen.push(c.keyword)
        shortcuts.push(c)
    }
    const engine = str(w.engine)
    return {
        appearance: {
            dim: num(a.dim, 0, 0.9, d.appearance.dim),
            blur: typeof a.blur === "boolean" ? a.blur : d.appearance.blur,
            panelOpacity: num(a.panelOpacity, 0.3, 1, d.appearance.panelOpacity),
            position: a.position === "center" ? "center" : "upper",
            font: str(a.font),   // "" = the default (JetBrainsMono Nerd Font)
            textSize: num(a.textSize, 0.85, 1.3, d.appearance.textSize)
        },
        web: { browser: str(w.browser) || d.web.browser, engine: engine.indexOf("{query}") >= 0 ? engine : d.web.engine },
        plugins: { disabled: disabled },
        shortcuts: shortcuts,
        keybinds: cleanKeybinds(o.keybinds)
    }
}

// For the shortcut form. others = the other shortcuts (not the one being edited).
function validateShortcut(entry, others) {
    const e = isObj(entry) ? entry : {}
    const errors = []
    const keyword = str(e.keyword).toLowerCase()
    if (!keyword) errors.push("Keyword is empty")
    else if (!validKeyword(keyword)) errors.push("Keyword: letters, digits and . _ - only, no spaces")
    else if ((others || []).some(o => o && str(o.keyword).toLowerCase() === keyword)) errors.push("“" + keyword + "” is already used")
    if (TYPES.indexOf(str(e.type)) < 0) errors.push("Type must be url, app or command")
    if (!str(e.target)) errors.push("Target is empty")
    const search = str(e.search)
    if (search && search.indexOf("{query}") < 0) errors.push("Search URL needs {query} where the text goes")
    return { ok: errors.length === 0, errors: errors }
}

// "DuckDuckGo" for a preset, else the URL's host.
function engineName(url) {
    const p = engines().find(e => e.url === url)
    if (p) return p.name
    const m = /^[a-z][a-z0-9+.-]*:\/\/([^\/?#]+)/i.exec(url || "")
    return m ? m[1] : "the web"
}

