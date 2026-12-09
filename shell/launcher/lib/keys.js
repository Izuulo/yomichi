.pragma library
// Key combos for Settings → Keybinds, in two spellings of the same thing:
//   app style "Ctrl+Shift+N" (Spotlight's own keys, matched against Qt key events) and
//   Hyprland style "SUPER + ALT + K" (the global key, written to ~/.config/hypr/spotlight-binds.lua).
// Pure: no Qt, no files. Qt key and modifier codes are the plain numbers behind Qt.Key_* and Qt.*Modifier.

const SHIFT = 0x02000000, CTRL = 0x04000000, ALT = 0x08000000, META = 0x10000000
const QT_ENTER = 0x01000005, QT_RETURN = 0x01000004, QT_BACKTAB = 0x01000002, QT_TAB = 0x01000001

// name: canonical; qt: Qt.Key_* code; hypr: the key name in a Hyprland bind; show: the text on a key chip
const KEYS = (function () {
    const t = []
    for (let c = 65; c <= 90; c++) { const n = String.fromCharCode(c); t.push({ name: n, qt: c, hypr: n, show: n }) }
    for (let c = 48; c <= 57; c++) { const n = String.fromCharCode(c); t.push({ name: n, qt: c, hypr: n, show: n }) }
    for (let i = 1; i <= 12; i++) t.push({ name: "F" + i, qt: 0x0100002f + i, hypr: "F" + i, show: "F" + i })
    const named = [
        ["Space", 0x20, "Space", "Space"], ["Return", QT_RETURN, "Return", "Enter"], ["Tab", QT_TAB, "Tab", "Tab"],
        ["Escape", 0x01000000, "Escape", "Esc"], ["Backspace", 0x01000003, "BackSpace", "Backspace"],
        ["Delete", 0x01000007, "Delete", "Del"], ["Home", 0x01000010, "Home", "Home"], ["End", 0x01000011, "End", "End"],
        ["PageUp", 0x01000016, "Prior", "PgUp"], ["PageDown", 0x01000017, "Next", "PgDn"],
        ["Left", 0x01000012, "Left", "←"], ["Up", 0x01000013, "Up", "↑"],
        ["Right", 0x01000014, "Right", "→"], ["Down", 0x01000015, "Down", "↓"],
        ["comma", 0x2c, "comma", ","], ["period", 0x2e, "period", "."], ["slash", 0x2f, "slash", "/"],
        ["minus", 0x2d, "minus", "-"], ["equal", 0x3d, "equal", "="], ["semicolon", 0x3b, "semicolon", ";"],
        ["apostrophe", 0x27, "apostrophe", "'"], ["bracketleft", 0x5b, "bracketleft", "["],
        ["bracketright", 0x5d, "bracketright", "]"], ["backslash", 0x5c, "backslash", "\\"], ["grave", 0x60, "grave", "`"]
    ]
    for (const n of named) t.push({ name: n[0], qt: n[1], hypr: n[2], show: n[3] })
    return t
})()
const MODS = { ctrl: "ctrl", control: "ctrl", alt: "alt", shift: "shift", super: "super", meta: "super", win: "super", mod4: "super" }

function keyBy(field, v) {
    const l = String(v).toLowerCase()
    return KEYS.find(k => String(k[field]).toLowerCase() === l) || null
}

function parse(combo) {
    if (typeof combo !== "string") return null
    const p = { ctrl: false, alt: false, shift: false, super: false, key: "" }
    for (const raw of combo.split("+")) {
        const part = raw.trim()
        if (!part) continue
        const m = MODS[part.toLowerCase()]
        if (m) { p[m] = true; continue }
        if (p.key) return null
        const k = keyBy("name", part) || keyBy("hypr", part)
        if (!k) return null
        p.key = k.name
    }
    return p.key ? p : null
}

function format(p) {
    const out = []
    if (p.super) out.push("Super")
    if (p.ctrl) out.push("Ctrl")
    if (p.alt) out.push("Alt")
    if (p.shift) out.push("Shift")
    return out.concat([p.key]).join("+")
}
function formatHypr(p) {
    const out = []
    if (p.super) out.push("SUPER")
    if (p.ctrl) out.push("CTRL")
    if (p.alt) out.push("ALT")
    if (p.shift) out.push("SHIFT")
    return out.concat([keyBy("name", p.key).hypr]).join(" + ")
}
function same(a, b) {
    const pa = parse(a), pb = parse(b)
    return !!pa && !!pb && format(pa) === format(pb)
}

// The app-style combo for a Qt key event; "" for a modifier on its own or a key not in the table.
function fromEvent(e) {
    if (!e) return ""
    const mods = e.modifiers | 0
    let code = e.key, shift = !!(mods & SHIFT)
    if (code === QT_ENTER) code = QT_RETURN
    if (code === QT_BACKTAB) { code = QT_TAB; shift = true }
    const k = KEYS.find(x => x.qt === code)
    if (!k) return ""
    return format({ super: !!(mods & META), ctrl: !!(mods & CTRL), alt: !!(mods & ALT), shift: shift, key: k.name })
}
function matches(combo, e) {
    const got = fromEvent(e)
    return !!got && same(combo, got)
}

function label(combo) {
    const p = parse(combo)
    if (!p) return "None"
    const out = []
    if (p.super) out.push("Super")
    if (p.ctrl) out.push("Ctrl")
    if (p.alt) out.push("Alt")
    if (p.shift) out.push("Shift")
    return out.concat([keyBy("name", p.key).show]).join("  ")
}

const TEXT_EDITING = ["A", "C", "V", "X", "Z"]
function validApp(combo) {
    const p = parse(combo)
    if (!p) return { ok: false, error: "Not a key Spotlight knows" }
    if (p.super) return { ok: false, error: "Super keys belong to Hyprland" }
    if (!p.ctrl && !p.alt) return { ok: false, error: "Needs Ctrl or Alt, so typing still works" }
    if (p.ctrl && !p.alt && !p.shift && TEXT_EDITING.indexOf(p.key) >= 0)
        return { ok: false, error: "Ctrl+" + p.key + " is for editing text" }
    return { ok: true, error: "" }
}
function validGlobal(combo) {
    const p = parse(combo)
    if (!p) return { ok: false, error: "Not a key Hyprland can bind" }
    if (!p.super && !p.ctrl && !p.alt) return { ok: false, error: "Needs Super, Ctrl or Alt" }
    return { ok: true, error: "" }
}

// The generated ~/.config/hypr/spotlight-binds.lua for settings.keybinds.global ({ tap, open }).
function hyprBinds(g) {
    const lines = [
        "-- Generated by Spotlight (Settings → Keybinds). Changes here are overwritten.",
        "-- spotlight.sh is in scripts/ next to this file (yomichi's hypr folder, wherever a dots profile put it).",
        'local here = (debug.getinfo(1, "S").source or ""):match("^@(.*)/[^/]+$") or (os.getenv("HOME") .. "/.config/hypr")',
        'local cmd = here .. "/scripts/spotlight.sh"'
    ]
    if (g && g.tap) lines.push('hl.bind("SUPER + SUPER_L", hl.dsp.exec_cmd(cmd), { release = true })')
    const p = g ? parse(g.open) : null
    if (p) lines.push('hl.bind("' + formatHypr(p) + '", hl.dsp.exec_cmd(cmd))')
    return lines.join("\n")
}

// Hyprland modmask bits: SHIFT 1, CTRL 4, ALT 8, SUPER 64.
function maskOf(p) { return (p.shift ? 1 : 0) | (p.ctrl ? 4 : 0) | (p.alt ? 8 : 0) | (p.super ? 64 : 0) }
function sig(p) { return maskOf(p) + ":" + keyBy("name", p.key).hypr.toLowerCase() }
// What else in `hyprctl -j binds` (parsed) already uses `combo`; [] when it's free or one of `own` (Spotlight's).
function hyprConflicts(combo, binds, own) {
    const p = parse(combo)
    if (!p || !Array.isArray(binds)) return []
    const want = sig(p)
    if ((own || []).map(parse).some(o => o && sig(o) === want)) return []
    return binds.filter(b => b && !b.submap && !b.mouse && (b.modmask + ":" + String(b.key).toLowerCase()) === want)
        .map(b => b.description || String(b.dispatcher || "").replace(/^HL\.Dispatcher\((.*)\)$/, "$1") || "another bind")
}
