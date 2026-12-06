.pragma library
// Pokémon party: the boxes. 32 boxes of 30 slots (6 × 5); a slot is a member or null. Pure like party.js:
// changes return { state, events } (or { error }) and never touch their input; take/put are the in-place helpers
// for callers that already cloned. See docs/specs/2026-12-06-party-box-design.md.

var BOXES = 32
var SLOTS = 30
var COLS = 6
var ROWS = 5
var WALLS = 16

function clone(x) { return JSON.parse(JSON.stringify(x)) }

function isIndex(n, max) { return typeof n === "number" && Math.floor(n) === n && n >= 0 && n < max }

function emptyBox() {
    const b = []
    for (let i = 0; i < SLOTS; i++) b.push(null)
    return b
}

function emptyBoxes() {
    const all = []
    for (let b = 0; b < BOXES; b++) all.push(emptyBox())
    return all
}

// The migration: members in order, box 0 slot 0 first; past 960 they are dropped.
function fromList(list) {
    const boxes = emptyBoxes()
    const l = Array.isArray(list) ? list : []
    for (let n = 0; n < l.length && n < BOXES * SLOTS; n++)
        boxes[Math.floor(n / SLOTS)][n % SLOTS] = l[n]
    return boxes
}

// Untrusted boxes from a save: always 32 × 30; bad entries and uids already in `seen` become null.
function read(raw, isMember, fill, seen) {
    const boxes = emptyBoxes()
    const s = seen || {}
    if (!Array.isArray(raw)) return boxes
    for (let b = 0; b < BOXES && b < raw.length; b++) {
        const box = raw[b]
        if (!Array.isArray(box)) continue
        for (let i = 0; i < SLOTS && i < box.length; i++) {
            const m = box[i]
            if (!isMember(m) || s[m.uid]) continue
            s[m.uid] = true
            boxes[b][i] = fill(m)
        }
    }
    return boxes
}

function boxesOf(state) { return state && Array.isArray(state.boxes) ? state.boxes : [] }

function members(state) {
    const out = []
    const boxes = boxesOf(state)
    for (let b = 0; b < boxes.length; b++)
        for (let i = 0; i < (boxes[b] || []).length; i++)
            if (boxes[b][i]) out.push(boxes[b][i])
    return out
}

function count(state) { return members(state).length }

function firstFree(state, fromBox) {
    const boxes = boxesOf(state)
    const start = isIndex(fromBox, BOXES) ? fromBox : 0
    for (let k = 0; k < BOXES; k++) {
        const b = (start + k) % BOXES
        for (let i = 0; i < SLOTS; i++)
            if (!boxes[b] || !boxes[b][i]) return { box: b, slot: i }
    }
    return null
}

function find(state, uid) {
    const team = (state && state.team) || []
    for (let t = 0; t < team.length; t++)
        if (team[t] && team[t].uid === uid) return { where: "team", index: t }
    const boxes = boxesOf(state)
    for (let b = 0; b < boxes.length; b++)
        for (let i = 0; i < (boxes[b] || []).length; i++)
            if (boxes[b][i] && boxes[b][i].uid === uid) return { where: "box", box: b, slot: i }
    return null
}

function at(state, f) {
    if (!f) return null
    if (f.where === "team") return (state.team || [])[f.index] || null
    if (f.where === "box") return (boxesOf(state)[f.box] || [])[f.slot] || null
    return null
}

// In place: removes the member at `f` (the team closes the gap, a box slot becomes null) and returns it.
function take(s, f) {
    if (!f) return null
    if (f.where === "team") return s.team.splice(f.index, 1)[0] || null
    const m = s.boxes[f.box][f.slot]
    s.boxes[f.box][f.slot] = null
    return m || null
}

// In place: puts `m` in the first free box slot from `fromBox` on; null when every slot is taken.
function put(s, m, fromBox) {
    const f = firstFree(s, fromBox)
    if (!f) return null
    if (!Array.isArray(s.boxes)) s.boxes = emptyBoxes()
    while (s.boxes.length < BOXES) s.boxes.push(emptyBox())
    s.boxes[f.box][f.slot] = m
    return f
}

function validTarget(t) {
    if (!t) return false
    if (t.where === "box") return isIndex(t.box, BOXES) && isIndex(t.slot, SLOTS)
    if (t.where === "team") return typeof t.index === "number" && Math.floor(t.index) === t.index && t.index >= 0
    return false
}

function move(state, uid, target, teamSize) {
    if (!validTarget(target)) return { error: "No such slot" }
    const f = find(state, uid)
    if (!f) return { error: "No such Pokémon" }
    const s = clone(state)
    if (!Array.isArray(s.team)) s.team = []
    if (!Array.isArray(s.boxes)) s.boxes = emptyBoxes()
    if (f.where === target.where && (f.where === "team"
            ? f.index === target.index
            : f.box === target.box && f.slot === target.slot))
        return { state: s, events: [] }

    if (f.where === "box" && target.where === "box") {
        const m = s.boxes[f.box][f.slot]
        s.boxes[f.box][f.slot] = s.boxes[target.box][target.slot] || null
        s.boxes[target.box][target.slot] = m
    } else if (f.where === "team" && target.where === "box") {
        const other = s.boxes[target.box][target.slot]
        const m = s.team[f.index]
        if (other) s.team[f.index] = other
        else {
            if (s.team.length <= 1) return { error: "The team needs one Pokémon" }
            s.team.splice(f.index, 1)
        }
        s.boxes[target.box][target.slot] = m
    } else if (f.where === "box" && target.where === "team") {
        const m = s.boxes[f.box][f.slot]
        if (target.index < s.team.length) {
            s.boxes[f.box][f.slot] = s.team[target.index]
            s.team[target.index] = m
        } else {
            if (s.team.length >= teamSize) return { error: "The team is full" }
            s.boxes[f.box][f.slot] = null
            s.team.push(m)
        }
    } else {
        const m = s.team.splice(f.index, 1)[0]
        s.team.splice(Math.min(target.index, s.team.length), 0, m)
    }
    return { state: s, events: [] }
}

function wall(state, box) {
    const w = state && Array.isArray(state.boxWalls) ? state.boxWalls[box] : undefined
    return isIndex(w, WALLS) ? w : box % WALLS
}

function setWall(state, box, w) {
    if (!isIndex(box, BOXES)) return { error: "No such slot" }
    if (!isIndex(w, WALLS)) return { error: "No such wallpaper" }
    const s = clone(state)
    const walls = []
    for (let b = 0; b < BOXES; b++) walls.push(wall(state, b))
    walls[box] = w
    s.boxWalls = walls
    return { state: s, events: [] }
}
