.pragma library
.import "modules.js" as Modules
// Bar edit mode's changes to the `bars` map ({ <monitor>: { left: [ids], right: [ids] } }). Pure: each function
// returns a new map and never touches its input. A module appears at most once per bar (it may be on several
// monitors); spacer / stretch / separator repeat. `index` is the gap the slot lands in on the target bar as drawn: the
// dragged slot is not counted, but any copy of the module already on that bar is. `add` takes that copy off and
// shifts the index down when it sat earlier on the same side; same-bar moves go through `move`, which removes the
// slot first. See docs/specs/2026-12-06-bar-edit-mode-design.md.

function copy(bars) { return JSON.parse(JSON.stringify(bars || {})); }
function known(id) { return !!(Modules.byId(id) || Modules.extra(id)); }
function sideOk(side) { return side === "left" || side === "right"; }
function clamp(i, n) { return Math.max(0, Math.min(n, Math.floor(Number(i) || 0))); }

// takes a module (not a spacer) off `bar` in place; returns where it was, or null
function take(bar, id) {
    if (Modules.extra(id)) return null;
    var sides = ["left", "right"];
    for (var s = 0; s < sides.length; s++) {
        var i = bar[sides[s]].indexOf(id);
        if (i >= 0) { bar[sides[s]].splice(i, 1); return { side: sides[s], index: i }; }
    }
    return null;
}

function newBar(bars, mon) {
    var n = copy(bars);
    if (!n[mon]) n[mon] = { left: [], right: [] };
    return n;
}

function removeBar(bars, mon) {
    var n = copy(bars);
    delete n[mon];
    return n;
}

function add(bars, mon, id, side, index) {
    if (!known(id) || !sideOk(side)) return copy(bars);
    var n = newBar(bars, mon);
    var b = n[mon];
    var was = take(b, id);
    if (was && was.side === side && was.index < index) index--;
    var list = b[side];
    list.splice(clamp(index, list.length), 0, id);
    return n;
}

function remove(bars, mon, side, index) {
    var n = copy(bars);
    var b = n[mon];
    if (b && sideOk(side) && index >= 0 && index < b[side].length) b[side].splice(index, 1);
    return n;
}

function move(bars, from, to) {
    var b = bars && from ? bars[from.mon] : null;
    if (!b || !sideOk(from.side) || !to || !to.mon || !sideOk(to.side)) return copy(bars);
    var id = b[from.side][from.index];
    if (id === undefined) return copy(bars);
    return add(remove(bars, from.mon, from.side, from.index), to.mon, id, to.side, to.index);
}

function available(bars, mon) {
    var b = (bars || {})[mon] || { left: [], right: [] };
    var on = {};
    b.left.concat(b.right).forEach(function (id) { on[id] = true; });
    return Modules.ids().filter(function (id) { return !on[id]; });
}

// slots: [{ side, center }] in screen order, without the slot being dragged. Left of the middle's centre is the left
// group; the index is how many of that group's slots have their centre left of x.
function dropIndex(slots, midX, x) {
    var side = x < midX ? "left" : "right";
    var index = 0;
    for (var i = 0; i < slots.length; i++) if (slots[i].side === side && slots[i].center < x) index++;
    return { side: side, index: index };
}
