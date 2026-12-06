.pragma library
// Pokémon party: the test save's cheats. Pure like shop.js: every change returns { state, events } or { error } and
// never touches its input. Each refuses unless `slot` is "test". See docs/specs/2026-12-06-party-saves-design.md.
.import "party.js" as Party
.import "idle.js" as Idle
.import "shop.js" as Shop
.import "dex.js" as Dex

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
    { name: "hatch", title: "Hatch eggs now", hint: "every egg hatches" }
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
function skip(state, slot, minutes, nowMs, dex, tz) {
    if (slot !== "test") return { error: REFUSE }
    if (!int(minutes) || minutes < 1 || minutes > SKIP_MAX) return { error: "Time: 1 minute to 24 h" }
    const s = Party.clone(state)
    s.lastTick = (state.lastTick || nowMs) - minutes * 60000
    const r = Idle.advance(s, nowMs, dex, tz)
    return { state: r.state, events: r.events }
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

// One cheat by name; `a` and `b` are what parse() gave. ctx = { dex, nowMs, today, tz }.
function run(name, state, slot, a, b, ctx) {
    const c = ctx || {}
    switch (name) {
    case "money": return money(state, slot, a)
    case "item": return item(state, slot, a, b)
    case "skip": return skip(state, slot, a, c.nowMs, c.dex, c.tz)
    case "give": return give(state, slot, a, b, c.dex, c.today)
    case "level": return level(state, slot, a, b, c.dex)
    case "hatch": return hatch(state, slot, c.dex, c.nowMs, c.tz)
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

// Turns the bar text for cheat `name` into run()'s `a` and `b`, or { error } saying what it takes.
function parse(name, text, state, dex) {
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
    }
    return { error: "No such cheat" }
}
