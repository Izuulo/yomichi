.pragma library
.import "modules.js" as Modules
// menubar's settings (~/.config/menubar/settings.json): defaults and cleaning a hand-edited file.
// Pure functions returning new plain objects; nothing here touches files.
//   bars         : { <monitor connector>: { left: [ids], right: [ids] } } — a monitor has a bar iff it's a key;
//                  ids are modules (once each) or Modules.EXTRAS (spacer / stretch / separator, any number)
//   trayHidden   : tray item ids that go behind the ⌃ overflow
//   notifications: { server: own the notification daemon (instead of mako), dnd }
//   edit         : { wiggle: pills wiggle in edit mode (on unless set to false) }
//   monitorNames : optional { <connector>: label } for the Display dropdown (default: the monitor's model)
//   bar          : { style: "strip" (one glass strip, flat pills) | "pills" (floating pills),
//                    frame: a thin frame around the screen (strip only), glass: the surface alpha, 0.35..1,
//                    outline: the primary-coloured outline around floating pills (pills only),
//                    scale: zoom of everything on the bar, 0.8..1.5, position: "top" (bottom, left/right come later) }
// `main` is the monitor that gets the default bar when the file has none (and where schema 1's lists go).

var LEGACY_SIDE = "DP-1";   // schema 1's "lgBar" meant this monitor

function layout() {
    return {
        left: Modules.LIST.filter(function (m) { return m.side === "left" && m.on; }).map(function (m) { return m.id; }),
        right: Modules.LIST.filter(function (m) { return m.side === "right" && m.on; }).map(function (m) { return m.id; })
    };
}

function defaults(main) {
    var bars = {};
    bars[main] = layout();
    return { bars: bars, trayHidden: [], notifications: { server: false, dnd: false }, edit: { wiggle: true }, monitorNames: {}, bar: cleanLook(null) };
}

var STYLES = ["strip", "pills"];
var POSITIONS = ["top"];   // pieces 2 (bottom) and 3 (left/right) add theirs
// below ~0.3 Hyprland's ignore_alpha drops the blur, so the glass can't go clearer than 0.35
function cleanLook(raw) {
    raw = raw && typeof raw === "object" ? raw : {};
    var g = typeof raw.glass === "number" && isFinite(raw.glass) ? raw.glass : 0.82;
    var sc = typeof raw.scale === "number" && isFinite(raw.scale) ? raw.scale : 1;
    return {
        style: STYLES.indexOf(raw.style) >= 0 ? raw.style : "strip",
        frame: raw.frame !== false,
        glass: Math.max(0.35, Math.min(1, g)),
        outline: raw.outline !== false,
        scale: Math.max(0.8, Math.min(1.5, sc)),
        position: POSITIONS.indexOf(raw.position) >= 0 ? raw.position : "top"
    };
}

// A screen without a saved bar gets none, unless no connected screen has one (another machine, a laptop
// without its usual monitors): then the main screen shows the first saved layout. Returns that key, or "".
function fallbackKey(bars, screenNames) {
    var keys = Object.keys(bars || {});
    if (!keys.length || !screenNames || !screenNames.length) return "";
    for (var i = 0; i < screenNames.length; i++) if (keys.indexOf(screenNames[i]) >= 0) return "";
    return keys[0];
}

function cleanNames(raw) {
    var out = {};
    if (!raw || typeof raw !== "object" || Array.isArray(raw)) return out;
    Object.keys(raw).forEach(function (k) { if (typeof raw[k] === "string" && raw[k]) out[k] = raw[k]; });
    return out;
}

function cleanIds(list, seen) {
    var out = [];
    if (!Array.isArray(list)) return out;
    for (var i = 0; i < list.length; i++) {
        var id = list[i];
        if (typeof id !== "string") continue;
        if (Modules.extra(id)) { out.push(id); continue; }   // spacers may repeat
        if (!Modules.byId(id) || seen[id]) continue;
        seen[id] = true;
        out.push(id);
    }
    return out;
}

function cleanBar(b) {
    var seen = {};
    b = b && typeof b === "object" ? b : {};
    return { left: cleanIds(b.left, seen), right: cleanIds(b.right, seen) };
}

// schema 1 (left/right/lgBar/lgModules) -> bars
function migrate(raw, main) {
    var bars = {};
    var d = layout();
    var hasLists = Array.isArray(raw.left) || Array.isArray(raw.right);
    var left = hasLists ? raw.left || [] : d.left, right = hasLists ? raw.right || [] : d.right;
    bars[main] = { left: left, right: right };
    if (raw.lgBar === true && main !== LEGACY_SIDE) {
        var lg = Array.isArray(raw.lgModules) ? raw.lgModules : ["workspaces", "clock"];
        var l = lg.filter(function (id) { return left.indexOf(id) >= 0 || id === "workspaces"; });
        bars[LEGACY_SIDE] = { left: l, right: lg.filter(function (id) { return l.indexOf(id) < 0; }) };
    }
    return bars;
}

function normalize(raw, main) {
    var d = defaults(main);
    if (!raw || typeof raw !== "object") return d;
    var src = raw.bars && typeof raw.bars === "object" && !Array.isArray(raw.bars) ? raw.bars
            : "left" in raw || "right" in raw || "lgBar" in raw ? migrate(raw, main) : d.bars;
    var bars = {};
    Object.keys(src).forEach(function (k) { bars[k] = cleanBar(src[k]); });
    return {
        bars: bars,
        trayHidden: Array.isArray(raw.trayHidden) ? raw.trayHidden.filter(function (x) { return typeof x === "string"; }) : [],
        notifications: {
            server: !!(raw.notifications && raw.notifications.server),
            dnd: !!(raw.notifications && raw.notifications.dnd)
        },
        edit: { wiggle: !(raw.edit && raw.edit.wiggle === false) },
        monitorNames: cleanNames(raw.monitorNames),
        bar: cleanLook(raw.bar)
    };
}

function copy(s) { return JSON.parse(JSON.stringify(s)); }

// Modules that aren't on `mon`'s bar, in registry order.
function hidden(s, mon) {
    var b = s.bars[mon] || { left: [], right: [] };
    var on = {};
    b.left.concat(b.right).forEach(function (id) { on[id] = true; });
    return Modules.ids().filter(function (id) { return !on[id]; });
}

// Put `id` on `mon`'s bar in `side` at `index` (counted without `id` itself); moves it if it's already there.
function place(s, mon, id, side, index) {
    var n = copy(s);
    if (!Modules.byId(id) || !n.bars[mon]) return n;
    var b = n.bars[mon];
    b.left = b.left.filter(function (x) { return x !== id; });
    b.right = b.right.filter(function (x) { return x !== id; });
    var list = side === "left" ? b.left : b.right;
    list.splice(Math.max(0, Math.min(list.length, index)), 0, id);
    return n;
}

function remove(s, mon, id) {
    var n = copy(s);
    var b = n.bars[mon];
    if (!b) return n;
    b.left = b.left.filter(function (x) { return x !== id; });
    b.right = b.right.filter(function (x) { return x !== id; });
    return n;
}

// Turn `mon`'s bar on (with the default layout) or off.
function setBar(s, mon, on) {
    var n = copy(s);
    if (on && !n.bars[mon]) n.bars[mon] = layout();
    if (!on) delete n.bars[mon];
    return n;
}

// Module on/off (the old Bar Settings face's switches; only the tests call it now, edit mode uses lib/edit.js): on adds `id` at the end of its default side, off takes it off the bar.
function setModule(s, mon, id, on) {
    var m = Modules.byId(id);
    var n = copy(s);
    var b = n.bars[mon];
    if (!m || !b) return n;
    var there = b.left.indexOf(id) >= 0 || b.right.indexOf(id) >= 0;
    if (on && !there) (m.side === "left" ? b.left : b.right).push(id);
    if (!on) return remove(n, mon, id);
    return n;
}

// Adds a spacer / stretch / separator at the end of the left group (next to the middle).
function addExtra(s, mon, id) {
    var n = copy(s);
    if (Modules.extra(id) && n.bars[mon]) n.bars[mon].left.push(id);
    return n;
}

function removeAt(s, mon, side, index) {
    var n = copy(s);
    var b = n.bars[mon];
    if (b && (side === "left" || side === "right") && index >= 0 && index < b[side].length) b[side].splice(index, 1);
    return n;
}

// Moves the slot at side/index one step (delta -1 / +1) through left, the middle, then right:
// the last slot on the left steps over the middle to become the first on the right, and back.
function move(s, mon, side, index, delta) {
    var n = copy(s);
    var b = n.bars[mon];
    if (!b || (side !== "left" && side !== "right") || index < 0 || index >= b[side].length) return n;
    var MID = {};
    var flat = b.left.concat([MID], b.right);
    var i = side === "left" ? index : b.left.length + 1 + index;
    var j = i + (delta < 0 ? -1 : 1);
    if (j < 0 || j >= flat.length) return n;
    var t = flat[i]; flat[i] = flat[j]; flat[j] = t;
    var m = flat.indexOf(MID);
    b.left = flat.slice(0, m);
    b.right = flat.slice(m + 1);
    return n;
}
