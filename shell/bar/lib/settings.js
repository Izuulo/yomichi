.pragma library
.import "modules.js" as Modules
// menubar's settings (~/.config/menubar/settings.json): defaults and cleaning a hand-edited file.
// Pure functions returning new plain objects; nothing here touches files.
//   bars         : { <monitor connector>: { left: [ids], right: [ids] } } — a monitor has a bar iff it's a key
//   trayHidden   : tray item ids that go behind the ⌃ overflow
//   notifications: { server: own the notification daemon (instead of mako), dnd }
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
    return { bars: bars, trayHidden: [], notifications: { server: false, dnd: false } };
}

function cleanIds(list, seen) {
    var out = [];
    if (!Array.isArray(list)) return out;
    for (var i = 0; i < list.length; i++) {
        var id = list[i];
        if (typeof id !== "string" || !Modules.byId(id) || seen[id]) continue;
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
        }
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
