.pragma library
// Pokémon party: the economy. Prices, the shop, buying seen species, Rare Candy and releasing. Pure like party.js:
// time and dice are arguments; every change returns { state, events } or { error } and never touches its input.
// See docs/specs/2026-12-05-party-idle-design.md ("Economy").
.import "party.js" as Party
.import "box.js" as Box

var LURE_MS = 3600000       // one Lure: an hour of twice the encounters
var EGG_MAX = 3             // eggs carried at once
var EGG_STEPS = 7200        // an egg's base steps; slower to catch = slower to hatch

function stone(name) { return { name: name, price: 2000, kind: "stone" } }

var ITEMS = {
    poke: { name: "Poké Ball", price: 200, kind: "ball", mult: 1 },
    great: { name: "Great Ball", price: 600, kind: "ball", mult: 1.5 },
    ultra: { name: "Ultra Ball", price: 1200, kind: "ball", mult: 2 },
    candy: { name: "Rare Candy", price: 2000, kind: "candy" },
    lure: { name: "Lure", price: 500, kind: "lure" },
    egg: { name: "Egg", price: 3000, kind: "egg" },
    "fire-stone": stone("Fire Stone"),
    "water-stone": stone("Water Stone"),
    "thunder-stone": stone("Thunder Stone"),
    "leaf-stone": stone("Leaf Stone"),
    "moon-stone": stone("Moon Stone"),
    "sun-stone": stone("Sun Stone"),
    "shiny-stone": stone("Shiny Stone"),
    "dusk-stone": stone("Dusk Stone")
}

function clone(x) { return JSON.parse(JSON.stringify(x)) }
function round100(x) { return Math.round(x / 100) * 100 }
function money(n) { return "₽ " + String(n).replace(/\B(?=(\d{3})+(?!\d))/g, ",") }
function rate(e) { return e && typeof e.captureRate === "number" ? e.captureRate : 255 }

// The level `id` evolves at from its previous stage; 0 for a base form (or unknown).
function evolveLevel(dex, id) {
    const e = dex ? dex[id] : null
    const prev = e && e.from ? dex[e.from] : null
    if (!prev || !prev.evolves) return 0
    for (const v of prev.evolves) if (v.to === id) return v.level
    return 0
}

// Steps an egg of `species` needs: 7200 × (1 + floor((255 − captureRate) / 64)).
function eggNeed(dex, species) {
    return EGG_STEPS * (1 + Math.floor((255 - rate(dex ? dex[species] : null)) / 64))
}
// Adds an egg of `species` to s.eggs (changes `s`) and returns it. The caller checks EGG_MAX.
function addEgg(s, species, dex) {
    const egg = { id: s.nextEgg || 1, species: species, steps: 0, need: eggNeed(dex, species) }
    s.nextEgg = egg.id + 1
    s.eggs.push(egg)
    return egg
}
// The base forms of a pool (ids or { id, weight }), in pool order without repeats.
function eggSpecies(pool, dex) {
    const out = []
    for (const x of pool || []) {
        const id = typeof x === "number" ? x : x && x.id
        if (dex && dex[id] && !dex[id].from && out.indexOf(id) < 0) out.push(id)
    }
    return out
}

// Buys `n` of `itemId`. Balls, candy and stones go to the bag, a Lure adds an hour to `lureUntil` (from `nowMs` or
// the running one), an egg holds a random base form of `eggPool` (the unlocked routes' pools). `rand` gives [0, 1).
function buy(state, itemId, n, nowMs, dex, rand, eggPool) {
    const item = ITEMS.hasOwnProperty(itemId) ? ITEMS[itemId] : null
    if (!item) return { error: "No such item" }
    n = Math.floor(Number(n) || 0)
    if (n < 1) return { error: "Nothing to buy" }
    const cost = item.price * n
    if ((state.wallet || 0) < cost) return { error: "Not enough money: " + money(cost) + " needed" }
    const s = clone(state)
    const event = { type: "shop", item: itemId, n: n, cost: cost }
    if (item.kind === "lure") {
        s.lureUntil = Math.max(s.lureUntil || 0, nowMs) + n * LURE_MS
    } else if (item.kind === "egg") {
        if (s.eggs.length + n > EGG_MAX) return { error: "You can carry " + EGG_MAX + " eggs" }
        const pool = eggSpecies(eggPool, dex)
        if (!pool.length) return { error: "No eggs for sale yet" }
        event.eggs = []
        for (let i = 0; i < n; i++) {
            const species = pool[Math.min(pool.length - 1, Math.floor(rand() * pool.length))]
            event.eggs.push(addEgg(s, species, dex).id)
        }
    } else {
        s.bag[itemId] = (s.bag[itemId] || 0) + n
    }
    s.wallet -= cost
    return { state: s, events: [event] }
}

// What a seen species costs in the Pokédex: round100(500 + (255 − captureRate) × 40). 0: it can't be bought
// (legendary, mythical, unknown, or no catch rate in the data yet).
function speciesPrice(dex, id) {
    const e = dex ? dex[id] : null
    if (!e || e.legendary || e.mythical || typeof e.captureRate !== "number") return 0
    return round100(500 + (255 - e.captureRate) * 40)
}

// Buys a seen species: it joins the team (or the first free box slot) at max(5, the level it evolves at). `dice` is Party.roll's
// { shiny, nature }.
function buySpecies(state, id, dex, dice, today) {
    const e = dex ? dex[id] : null
    if (!e) return { error: "Unknown Pokémon" }
    const price = speciesPrice(dex, id)
    if (!price) return { error: e.name + " can't be bought" }
    if (state.seen.indexOf(id) < 0) return { error: "You haven't seen " + e.name + " yet" }
    if ((state.wallet || 0) < price) return { error: "Not enough money: " + money(price) + " needed" }
    const s = clone(state)
    const level = Math.max(Party.PACE.joinLevel, evolveLevel(dex, id))
    const m = Party.member(s.nextUid++, id, dice, today, { how: "bought", route: "", level: level, date: today }, s.seed)
    m.level = level
    const p = Party.place(s, m)
    if (!p) return { error: "The boxes are full" }
    s.wallet -= price
    Party.addCaught(s, id)
    return { state: s, events: [Object.assign({ type: "joined", uid: m.uid, species: id, shiny: m.shiny }, p,
                                              { price: price })] }
}

function dropItem(s, itemId) {
    s.bag[itemId]--
    if (s.bag[itemId] <= 0) delete s.bag[itemId]
}

// Rare Candy: +1 level, then evolutions settle as after a sync.
function useCandy(state, uid, dex) {
    const f = Party.find(state, uid)
    if (!f) return { error: "No such Pokémon" }
    if (!((state.bag || {}).candy > 0)) return { error: "No Rare Candy" }
    const m0 = Party.at(state, f)
    if (m0.level >= Party.PACE.maxLevel) return { error: Party.displayName(m0, dex) + " is at the top level" }
    const s = clone(state)
    dropItem(s, "candy")
    const m = Party.at(s, f)
    m.level++
    const events = [{ type: "level", uid: uid, species: m.species, from: m.level - 1, to: m.level }]
    Party.settle(s, m, dex, events)
    return { state: s, events: events }
}

// Lets a Pokémon go for ₽ level × 10. The team keeps at least one.
function release(state, uid) {
    const f = Party.find(state, uid)
    if (!f) return { error: "No such Pokémon" }
    if (f.where === "team" && state.team.length <= 1) return { error: "The team needs one Pokémon" }
    const s = clone(state)
    const m = Box.take(s, f)
    const pay = m.level * 10
    s.wallet = (s.wallet || 0) + pay
    return { state: s, events: [{ type: "released", uid: uid, species: m.species, level: m.level, money: pay }] }
}
