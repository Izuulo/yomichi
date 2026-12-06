.pragma library
// Pokémon party: the leader walking on the desktop (Walker.qml). Pure: Hyprland's window list in, walkable edges out,
// and a little brain that steps the walker. Coordinates are the monitor's logical pixels; (x, y) is the feet.
// See docs/specs/2026-12-06-party-leader-design.md.

var WALK = {
    gravity: 1400,       // px/s²
    speed: 60,           // walking, px/s
    minSeg: 40,          // shorter edge pieces are not walkable
    margin: 6,           // how close to an edge the feet go
    hopX: 260,           // a hop reaches this far across...
    hopUp: 160,          // ...and this far up
    hopIn: 30,           // lands this far inside the target
    hopT: 0.6,           // seconds in the air
    hopChance: 0.6, dropChance: 0.4, stopChance: 0.12,   // stopChance is per second
    idleMin: 1.5, idleMax: 6, landMin: 0.3, landMax: 1,
    maxDt: 0.1
}

// Is this window's top edge drawn above that one? special > floating (newest focus first) > tiled.
function rank(c, special) {
    if (special && c.workspace && c.workspace.name === special) return 3
    return c.floating || c.pinned ? 2 : 1
}
function above(b, a, special) {
    const rb = rank(b, special), ra = rank(a, special)
    if (rb !== ra) return rb > ra
    return ra === 2 && (b.focusHistoryID || 0) < (a.focusHistoryID || 0)
}

// [x1, x2] minus each of `cuts`.
function subtract(x1, x2, cuts) {
    let parts = [[x1, x2]]
    for (const c of cuts) {
        const next = []
        for (const p of parts) {
            if (c[1] <= p[0] || c[0] >= p[1]) { next.push(p); continue }
            if (c[0] > p[0]) next.push([p[0], c[0]])
            if (c[1] < p[1]) next.push([c[1], p[1]])
        }
        parts = next
    }
    return parts
}

// Hyprland's clients and one monitor (hyprctl -j) -> { fullscreen, width, floor, half, list: [{ id, wx, x1, x2, y }] }.
// `wx` is the window's left edge (the walker rides it); the floor is the last piece, id "floor".
// opts: { spriteH, half } — edges so high that the sprite would cover the reserved top (the bar) are skipped.
function platforms(clients, mon, opts) {
    opts = opts || {}
    const scale = mon.scale || 1
    const width = Math.round(mon.width / scale), height = Math.round(mon.height / scale)
    const res = mon.reserved || [0, 0, 0, 0]
    const ws = mon.activeWorkspace ? mon.activeWorkspace.id : null
    const special = mon.specialWorkspace && mon.specialWorkspace.name ? mon.specialWorkspace.name : ""
    const wins = []
    let fullscreen = false
    for (const c of clients || []) {
        if (!c || c.mapped === false || c.hidden || !c.at || !c.size || !c.workspace) continue
        const onSpecial = special && c.workspace.name === special
        if (c.workspace.id !== ws && !onSpecial) continue
        if (c.fullscreen && !onSpecial) fullscreen = true
        wins.push({ c: c, l: c.at[0] - mon.x, t: c.at[1] - mon.y, r: c.at[0] - mon.x + c.size[0], b: c.at[1] - mon.y + c.size[1] })
    }
    const list = []
    const top = (res[1] || 0) + (opts.spriteH || 0)
    for (const w of wins) {
        if (w.t < top || w.t >= height) continue
        const cuts = []
        for (const o of wins) if (o !== w && above(o.c, w.c, special) && o.t <= w.t && w.t < o.b) cuts.push([o.l, o.r])
        const lo = Math.max(0, w.l), hi = Math.min(width, w.r)
        for (const p of subtract(lo, hi, cuts)) if (p[1] - p[0] >= WALK.minSeg)
            list.push({ id: w.c.address, wx: w.l, x1: p[0], x2: p[1], y: w.t })
    }
    const floor = height - (res[3] || 0)
    list.push({ id: "floor", wx: 0, x1: 0, x2: width, y: floor })
    return { fullscreen: fullscreen, width: width, floor: floor, half: opts.half || 20, list: list }
}

function between(rand, lo, hi) { return lo + rand() * (hi - lo) }

// A new walker: falling in from the top, somewhere in the middle 80 %.
function spawn(world, rand) {
    return { x: Math.round(world.width * (0.1 + 0.8 * rand())), y: 0, vx: 0, vy: 0, mode: "fall", on: "", rel: 0,
             dir: rand() < 0.5 ? -1 : 1, timer: 0 }
}

function pieceAt(world, id, x) {
    for (const p of world.list) if (p.id === id && x >= p.x1 && x <= p.x2) return p
    return null
}

function falling(s, vx) { s.mode = "fall"; s.on = ""; s.vx = vx; s.vy = 0; return s }

// Where a hop from the edge `x` (direction dir) would land on q: just inside q, ahead of the edge.
function hopLanding(q, x, dir) {
    return dir > 0 ? Math.max(q.x1, x) + WALK.hopIn : Math.min(q.x2, x) - WALK.hopIn
}

// The nearest platform ahead of the edge `x` (direction dir) that a hop reaches from height y, or null. A platform
// lower down that runs on under the edge (the floor) counts: the hop goes down onto it.
function hopTarget(world, from, x, y, dir) {
    let best = null, dist = 1e9
    for (const q of world.list) {
        if (q.id === from.id && q.y === from.y) continue
        if (q.y < y - WALK.hopUp || Math.abs(q.y - y) < 8) continue
        const tx = hopLanding(q, x, dir)
        const across = (tx - x) * dir
        if (tx < q.x1 || tx > q.x2 || across <= 0 || across > WALK.hopX + WALK.hopIn) continue
        const d = across + Math.abs(q.y - y) * 0.5
        if (d < dist) { dist = d; best = q }
    }
    return best
}

// One step of `dt` seconds -> the next walker (a new object).
function step(w, world, dt, rand) {
    dt = Math.min(Math.max(dt, 0), WALK.maxDt)
    const s = { x: w.x, y: w.y, vx: w.vx, vy: w.vy, mode: w.mode, on: w.on, rel: w.rel, dir: w.dir, timer: w.timer }
    const lo = world.half, hi = world.width - world.half

    if (s.mode === "fall") {
        const prevY = s.y
        s.vy += WALK.gravity * dt
        s.y += s.vy * dt
        s.x += s.vx * dt
        if (s.x < lo) { s.x = lo; s.vx = 0 }
        if (s.x > hi) { s.x = hi; s.vx = 0 }
        if (s.vy <= 0) return s
        let land = null
        for (const p of world.list)
            if (prevY <= p.y && s.y >= p.y && s.x >= p.x1 && s.x <= p.x2 && (!land || p.y < land.y)) land = p
        if (land) {
            s.y = land.y; s.vx = 0; s.vy = 0; s.mode = "idle"; s.on = land.id; s.rel = s.x - land.wx
            s.timer = between(rand, WALK.landMin, WALK.landMax)
        }
        return s
    }

    // standing: ride the platform it stands on
    const any = world.list.find(function (p) { return p.id === s.on })
    if (!any) return falling(s, 0)
    s.x = any.wx + s.rel
    const p = pieceAt(world, s.on, s.x)
    if (!p) return falling(s, 0)
    s.y = p.y

    if (s.mode === "idle") {
        s.timer -= dt
        if (s.timer <= 0) { s.mode = "walk"; s.dir = rand() < 0.5 ? -1 : 1 }
        return s
    }

    // walk
    if (rand() < WALK.stopChance * dt) { s.mode = "idle"; s.timer = between(rand, WALK.idleMin, WALK.idleMax); return s }
    const floor = p.id === "floor"
    const left = floor ? Math.max(p.x1 + WALK.margin, lo) : p.x1 + WALK.margin
    const right = floor ? Math.min(p.x2 - WALK.margin, hi) : p.x2 - WALK.margin
    const nx = s.x + s.dir * WALK.speed * dt
    if (nx >= left && nx <= right) { s.x = nx; s.rel = s.x - p.wx; return s }

    const edge = s.dir > 0 ? right : left
    const target = rand() < WALK.hopChance ? hopTarget(world, p, edge, p.y, s.dir) : null
    if (target) {
        s.x = (s.dir > 0 ? p.x2 : p.x1) + s.dir           // launch from just past the end: it can't land back here
        const tx = hopLanding(target, s.x, s.dir)
        // a drop gets more time in the air, so every hop starts upward (40 px above the edge at least)
        const drop = target.y - p.y
        const T = drop > 0 ? Math.max(WALK.hopT, Math.sqrt(2 * (drop + 40) / WALK.gravity)) : WALK.hopT
        falling(s, (tx - s.x) / T)
        s.vy = (target.y - s.y - 0.5 * WALK.gravity * T * T) / T
        return s
    }
    if (!floor && rand() < WALK.dropChance) {
        s.x = (s.dir > 0 ? p.x2 : p.x1) + s.dir * 2
        return falling(s, s.dir * WALK.speed)
    }
    s.dir = -s.dir
    s.x = Math.min(Math.max(s.x, left), right)
    s.rel = s.x - p.wx
    return s
}
