.pragma library
.import "modules.js" as Modules
// menubar's settings (~/.config/menubar/settings.json): defaults and cleaning a hand-edited file.
// Pure functions returning new plain objects; nothing here touches files.
//   left / right : module ids in bar order (a module is shown iff it's in one of them)
//   lgBar        : also show a bar on the LG (DP-1)
//   lgModules    : module ids on the LG bar
//   trayHidden   : tray item ids that go behind the ⌃ overflow
//   notifications: { server: own the notification daemon (instead of mako), dnd }

function defaults() {
    return {
        left: Modules.LIST.filter(function (m) { return m.side === "left" && m.on; }).map(function (m) { return m.id; }),
        right: Modules.LIST.filter(function (m) { return m.side === "right" && m.on; }).map(function (m) { return m.id; }),
        lgBar: false,
        lgModules: ["workspaces", "clock"],
        trayHidden: [],
        notifications: { server: false, dnd: false }
    };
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

function normalize(raw) {
    var d = defaults();
    if (!raw || typeof raw !== "object") return d;
    var seen = {};
    var hasLists = Array.isArray(raw.left) || Array.isArray(raw.right);
    var out = {
        left: hasLists ? cleanIds(raw.left, seen) : d.left,
        right: hasLists ? cleanIds(raw.right, seen) : d.right,
        lgBar: typeof raw.lgBar === "boolean" ? raw.lgBar : d.lgBar,
        lgModules: Array.isArray(raw.lgModules) ? cleanIds(raw.lgModules, {}) : d.lgModules,
        trayHidden: Array.isArray(raw.trayHidden) ? raw.trayHidden.filter(function (x) { return typeof x === "string"; }) : [],
        notifications: {
            server: !!(raw.notifications && raw.notifications.server),
            dnd: !!(raw.notifications && raw.notifications.dnd)
        }
    };
    return out;
}

// Modules that are in neither list (off), in registry order.
function hidden(s) {
    var on = {};
    s.left.concat(s.right).forEach(function (id) { on[id] = true; });
    return Modules.ids().filter(function (id) { return !on[id]; });
}

// Turn a module on (appended to its default side) or off.
function toggle(s, id) {
    var n = normalize(JSON.parse(JSON.stringify(s)));
    var li = n.left.indexOf(id), ri = n.right.indexOf(id);
    if (li >= 0) n.left.splice(li, 1);
    else if (ri >= 0) n.right.splice(ri, 1);
    else {
        var m = Modules.byId(id);
        if (!m) return n;
        (m.side === "left" ? n.left : n.right).push(id);
    }
    return n;
}

// Move a module one step: dir -1 = left, +1 = right. Crosses from the end of the left group to the start of the
// right group and back, so every module can reach every slot.
function move(s, id, dir) {
    var n = normalize(JSON.parse(JSON.stringify(s)));
    var all = n.left.concat(["|"]).concat(n.right);
    var i = all.indexOf(id);
    if (i < 0) return n;
    var j = i + dir;
    if (j < 0 || j >= all.length) return n;
    var t = all[j]; all[j] = all[i]; all[i] = t;
    var bar = all.indexOf("|");
    n.left = all.slice(0, bar);
    n.right = all.slice(bar + 1);
    return n;
}
