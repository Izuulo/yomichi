.pragma library
// Pokémon party: the test save's cheats. Pure like shop.js: every change returns { state, events } or { error } and
// never touches its input. Each refuses unless `slot` is "test". See docs/specs/2026-12-06-party-saves-design.md.
.import "party.js" as Party
.import "idle.js" as Idle
.import "shop.js" as Shop
.import "dex.js" as Dex
.import "moves.js" as Moves

var REFUSE = "Cheats only work in the test save"
var MONEY_MAX = 10000000
var ITEM_MAX = 999
var SKIP_MAX = 1440         // a day, the idle loop's cap

// The Saves tab's cheat rows, in this order. `hint` says what the bar text takes.
var LIST = [
    { name: "money", title: "Add money", hint: "an amount, e.g. 50000 (empty: 10,000)" },
    { name: "item", title: "Add items", hint: "an item and a count, e.g. candy 5 or fire stone 2" },
    { name: "skip", title: "Skip time", hint: "minutes or hours, e.g. 90 or 2h (empty: 1 h, at most 24 h)" },
    { name: "give", title: "Give a Pokémon", hint: "a name, add shiny for a shiny one, e.g. eevee shiny" },
    { name: "level", title: "Set a level", hint: "a level for the leader, or a name and a level, e.g. pikachu 40" },
    { name: "hatch", title: "Hatch eggs now", hint: "every egg hatches" },
    { name: "heal", title: "Heal the team", hint: "full HP and PP, no status" },
    { name: "teach", title: "Teach a move", hint: "a name and a move, e.g. pikachu thunderbolt (replaces the 4th)" }
]

function int(x) { return typeof x === "number" && Number.isInteger(x) }

function money(state, slot, n) {
    if (slot !== "test") return { error: REFUSE }
    if (!int(n) || n < 1 || n > MONEY_MAX) return { error: "Amount: 1 to 10,000,000" }
    const s = Party.clone(state)
    s.wallet = (s.wallet || 0) + n
    return { state: s, events: [] }
}

// Any bag item the shop sells (balls, candy, lure, stones); not eggs, which aren't bag items.
function item(state, slot, key, n) {
    if (slot !== "test") return { error: REFUSE }
    const it = Shop.ITEMS.hasOwnProperty(key) ? Shop.ITEMS[key] : null
    if (!it || it.kind === "egg") return { error: "No such item" }
    if (n === undefined || n === null || n === 0) n = 1
    if (!int(n) || n < 1 || n > ITEM_MAX) return { error: "Count: 1 to 999" }
    const s = Party.clone(state)
    s.bag = s.bag || {}
    s.bag[key] = (s.bag[key] || 0) + n
    return { state: s, events: [] }
}

// Plays `minutes` of idle time now, as if the save had been away that much longer.
function skip(state, slot, minutes, nowMs, dex, tz, moves) {
    if (slot !== "test") return { error: REFUSE }
    if (!int(minutes) || minutes < 1 || minutes > SKIP_MAX) return { error: "Time: 1 minute to 24 h" }
    const s = Party.clone(state)
    s.lastTick = (state.lastTick || nowMs) - minutes * 60000
    const r = Idle.advance(s, nowMs, dex, tz, moves)
    return { state: r.state, events: r.events, fights: r.fights }
}

// Any species joins at the join level, evolved forms too: into the team while it has room, else the first free box slot.
function give(state, slot, species, shiny, dex, today) {
    if (slot !== "test") return { error: REFUSE }
    species = Number(species)
    if (!dex || !dex[species]) return { error: "Unknown Pokémon" }
    const s = Party.clone(state)
    const m = Party.member(s.nextUid++, species, { shiny: !!shiny, nature: "Hardy" }, today,
                           { how: "cheat", route: "", level: Party.PACE.joinLevel, date: today }, s.seed)
    const p = Party.place(s, m)
    if (!p) return { error: "The boxes are full" }
    Party.addCaught(s, species)
    return { state: s, events: [Object.assign({ type: "joined", uid: m.uid, species: species, shiny: m.shiny }, p)] }
}

// Sets a member's level (XP back to 0); single-way evolutions it reached then happen as after a sync.
function level(state, slot, uid, lvl, dex) {
    if (slot !== "test") return { error: REFUSE }
    const f = Party.find(state, uid)
    if (!f) return { error: "No such Pokémon" }
    if (!int(lvl) || lvl < 1 || lvl > Party.PACE.maxLevel) return { error: "Level: 1 to " + Party.PACE.maxLevel }
    const s = Party.clone(state)
    const m = Party.at(s, f)
    const from = m.level
    m.level = lvl
    m.xp = 0
    const events = []
    if (lvl !== from) events.push({ type: "level", uid: uid, species: m.species, from: from, to: lvl })
    Party.settle(s, m, dex, events)
    return { state: s, events: events }
}

// Every egg hatches now, with the dice of the current minute. The hatches are noted in the journal too.
function hatch(state, slot, dex, nowMs, tz) {
    if (slot !== "test") return { error: REFUSE }
    if (!state.eggs || !state.eggs.length) return { error: "No eggs" }
    const s = Party.clone(state)
    const events = []
    Idle.walkEggs(s, Infinity, dex, nowMs, Idle.dayOf(nowMs, tz), Idle.rng(s.seed, Math.floor(nowMs / 60000)), events)
    return { state: s, events: events }
}

// The team to full HP and PP, no status.
function heal(state, slot, nowMs) {
    if (slot !== "test") return { error: REFUSE }
    const s = Party.clone(state)
    for (const m of s.team) Idle.healFull(m, nowMs)
    return { state: s, events: [] }
}

// Teaches any move in moves.json: a free slot, else it replaces the 4th.
function teach(state, slot, uid, id, moves) {
    if (slot !== "test") return { error: REFUSE }
    const f = Party.find(state, uid)
    if (!f) return { error: "No such Pokémon" }
    const mv = Moves.info(moves, id)
    if (!mv) return { error: "No such move" }
    const s = Party.clone(state)
    const m = Party.at(s, f)
    if (!Array.isArray(m.moves)) m.moves = []
    if (m.moves.some(function (x) { return x.id === id })) return { error: "It knows " + mv.name + " already" }
    let forgot = 0
    if (m.moves.length < Moves.MAX) m.moves.push({ id: id, pp: 1 })
    else { forgot = m.moves[Moves.MAX - 1].id; m.moves[Moves.MAX - 1] = { id: id, pp: 1 } }
    if (!m.learnedTo) m.learnedTo = m.level
    return { state: s, events: [{ type: "learned", uid: m.uid, species: m.species, move: id, forgot: forgot }] }
}

// One cheat by name; `a` and `b` are what parse() gave. ctx = { dex, moves, nowMs, today, tz }.
function run(name, state, slot, a, b, ctx) {
    const c = ctx || {}
    switch (name) {
    case "money": return money(state, slot, a)
    case "item": return item(state, slot, a, b)
    case "skip": return skip(state, slot, a, c.nowMs, c.dex, c.tz, c.moves)
    case "give": return give(state, slot, a, b, c.dex, c.today)
    case "level": return level(state, slot, a, b, c.dex)
    case "hatch": return hatch(state, slot, c.dex, c.nowMs, c.tz)
    case "heal": return heal(state, slot, c.nowMs)
    case "teach": return teach(state, slot, a, b, c.moves)
    }
    return { error: "No such cheat" }
}

// ---- the bar text ----
function words(text) {
    const t = String(text || "").trim()
    return t ? t.split(/\s+/) : []
}

// The member called `name` (nickname or species name, any case): team before the boxes, an exact name before a prefix.
function named(state, name, dex) {
    const q = name.toLowerCase()
    const all = Party.members(state)
    const label = function (m) { return Party.displayName(m, dex).toLowerCase() }
    const species = function (m) { return Party.speciesName(dex, m.species).toLowerCase() }
    for (const m of all) if (label(m) === q || species(m) === q) return m
    for (const m of all) if (label(m).indexOf(q) === 0 || species(m).indexOf(q) === 0) return m
    return null
}

// The move called `name` (any case, spaces or dashes), or 0.
function moveNamed(moves, name) {
    const q = name.toLowerCase().replace(/[\s-]+/g, " ")
    for (const k in moves || {}) if (String(moves[k].name).toLowerCase().replace(/[\s-]+/g, " ") === q) return Number(k)
    return 0
}

// Turns the bar text for cheat `name` into run()'s `a` and `b`, or { error } saying what it takes. `moves` (moves.json)
// is for teach.
function parse(name, text, state, dex, moves) {
    const t = String(text || "").trim()
    const w = words(t)
    switch (name) {
    case "money": {
        if (!t) return { a: 10000, b: 0 }
        const n = t.replace(/[,_]/g, "")
        if (!/^\d+$/.test(n) || Number(n) < 1) return { error: "Amount: a number" }
        return { a: Number(n), b: 0 }
    }
    case "item": {
        let n = 1
        if (w.length > 1 && /^\d+$/.test(w[w.length - 1])) n = Number(w.pop())
        if (!w.length) return { error: "Item: e.g. candy 5" }
        return { a: w.join("-").toLowerCase(), b: n }
    }
    case "skip": {
        if (!t) return { a: 60, b: 0 }
        const m = /^(\d+(?:\.\d+)?)\s*(m|min|h)?$/i.exec(t)
        if (!m) return { error: "Time: minutes or e.g. 2h" }
        const minutes = Math.round(Number(m[1]) * (m[2] && m[2].toLowerCase() === "h" ? 60 : 1))
        if (minutes < 1) return { error: "Time: minutes or e.g. 2h" }
        return { a: minutes, b: 0 }
    }
    case "give": {
        let shiny = false
        if (w.length && w[w.length - 1].toLowerCase() === "shiny") { w.pop(); shiny = true }
        const rest = w.join(" ")
        if (!rest) return { error: "Name: e.g. eevee shiny" }
        const hit = Dex.search(dex, rest, 1)
        if (!hit.length) return { error: "No Pokémon called " + rest }
        return { a: hit[0].id, b: shiny }
    }
    case "level": {
        if (!w.length || !/^\d+$/.test(w[w.length - 1])) return { error: "Level: e.g. 40 or pikachu 40" }
        const lvl = Number(w.pop())
        const who = w.join(" ")
        const m = who ? named(state, who, dex) : (state.team || [])[0]
        if (!m) return { error: "No Pokémon called " + (who || "that") }
        return { a: m.uid, b: lvl }
    }
    case "hatch": return { a: 0, b: 0 }
    case "heal": return { a: 0, b: 0 }
    case "teach": {
        // the name may be several words, and so may the move: try every split, the shortest name first
        for (let i = 1; i < w.length; i++) {
            const m = named(state, w.slice(0, i).join(" "), dex)
            const id = moveNamed(moves, w.slice(i).join(" "))
            if (m && id) return { a: m.uid, b: id }
        }
        return { error: "Name and move: e.g. pikachu thunderbolt" }
    }
    }
    return { error: "No such cheat" }
}
