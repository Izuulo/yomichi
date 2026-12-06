.pragma library
// Pokémon party: the idle loop. The team walks its route one minute at a time; each minute has its own dice
// (rng(seed, minute)), so the same save advanced to the same time always ends the same, however often or in how
// many pieces it is advanced. Pure: time, the Pokédex and the time zone are arguments.
// See docs/specs/2026-12-05-party-idle-design.md.
.import "party.js" as Party
.import "routes.js" as Routes

var IDLE = {
    maxMs: 86400000,        // at most 24 h are simulated; older time is skipped
    tickMs: 60000,          // one tick = one minute
    encounterPer: 30,       // encounter chance per tick = pace / 30
    boxMax: 120,
    wildShiny: 256,         // a caught wild Pokémon is shiny 1 in 256
    eggOdds: 40,            // a win finds an egg 1 in 40
    eggMax: 3,              // eggs carried at most; an extra find pays eggExtra
    eggExtra: 500,
    eggSteps: 7200,         // steps to hatch = eggSteps × (1 + floor((255 − captureRate) / 64))
    eggShiny: 128,
    winXp: 0.5,             // XP per win = wild level × winXp
    winMoney: 3,            // ₽ per win = wild level × winMoney
    legendaryOdds: 100,     // with 8 badges, a Summit encounter is legendary 1 in 100
    lureMs: 3600000,
    journalMax: 200,
    noThrowMs: 3600000,     // "no balls" / "box full" is told once per hour
    balls: { poke: 1, great: 1.5, ultra: 2 }
}

// ---- dice ----
function hash(a, b) {
    let h = (a >>> 0) ^ 0x9e3779b9
    h = Math.imul(h ^ (b >>> 0), 0x85ebca6b)
    h ^= h >>> 13
    h = Math.imul(h, 0xc2b2ae35)
    h ^= h >>> 16
    h = Math.imul(h ^ 0x27d4eb2f, 0x165667b1)
    h ^= h >>> 15
    return h >>> 0
}
// mulberry32 seeded with hash(seed, tick): a function giving numbers in [0, 1).
function rng(seed, tick) {
    let a = hash(seed, tick)
    return function () {
        a = (a + 0x6d2b79f5) >>> 0
        let t = a
        t = Math.imul(t ^ (t >>> 15), t | 1)
        t ^= t + Math.imul(t ^ (t >>> 7), t | 61)
        return ((t ^ (t >>> 14)) >>> 0) / 4294967296
    }
}
function pickWeighted(list, rand) {
    let total = 0
    for (const p of list) total += p.weight
    let x = rand() * total
    for (const p of list) { x -= p.weight; if (x < 0) return p.id }
    return list.length ? list[list.length - 1].id : 0
}
function pickNature(rand) {
    const names = Object.keys(Party.NATURES)
    return names[Math.min(names.length - 1, Math.floor(rand() * names.length))]
}

// ---- rules ----
function clamp(x, lo, hi) { return Math.max(lo, Math.min(hi, x)) }
function captureRate(dex, id) {
    const e = dex && dex[id]
    return e && typeof e.captureRate === "number" ? e.captureRate : 45
}
// "YYYY-MM-DD" of `ms` in a zone `tzOffsetMin` minutes ahead of UTC (−new Date().getTimezoneOffset()).
function dayOf(ms, tzOffsetMin) { return new Date(ms + (tzOffsetMin || 0) * 60000).toISOString().slice(0, 10) }

// Steps per second on `day`: contributions speed the trainer up, up to double at 10.
function pace(state, day) {
    const c = state && state.recent ? (state.recent[day] || 0) : 0
    return 1 + Math.min(1, c / 10)
}
function lured(state, ms) { return ms < (state.lureUntil || 0) }
function encounterChance(state, ms, day) {
    return pace(state, day) / IDLE.encounterPer * (lured(state, ms) ? 2 : 1)
}

function winChance(power, wildLevel) { return clamp(0.5 + (power - wildLevel) / 20, 0.1, 0.98) }

// The team's best answer to a wild Pokémon: the member with the highest level × type multiplier.
function fight(team, wildSpecies, wildLevel, dex) {
    const wild = dex && dex[wildSpecies] ? dex[wildSpecies].types : []
    let power = 0, by = 0
    for (const m of team || []) {
        const types = dex && dex[m.species] ? dex[m.species].types : []
        const p = m.level * Routes.typeMult(types, wild)
        if (!by || p > power) { power = p; by = m.uid }
    }
    return { power: power, chance: winChance(power, wildLevel), by: by }
}

function catchChance(rate, ball) {
    return clamp((rate || 0) / 255 * (IDLE.balls[ball] || 0), 0.05, 0.95)
}

// The ball to throw: the best one for a species not caught yet, a Poké Ball for anything else; "" when none.
function pickBall(state, isNew) {
    const bag = state.bag || {}
    const order = isNew ? ["ultra", "great", "poke"] : ["poke"]
    for (const b of order) if ((bag[b] || 0) > 0) return b
    return ""
}

// A dex from before the top-up has no catch rates: no routes until then.
function ready(dex) {
    for (const k in dex || {}) if (typeof dex[k].captureRate === "number") return true
    return false
}

// ---- the loop ----
function note(s, events, e) {
    s.journal.push(e)
    events.push(e)
}
function toldWithin(s, type, why, ms) {
    for (let i = s.journal.length - 1; i >= 0; i--) {
        const j = s.journal[i]
        if (j.t <= ms - IDLE.noThrowMs) return false
        if (j.type === type && j.why === why) return true
    }
    return false
}
function place(s, m) {
    const where = s.team.length < Party.PACE.teamSize ? "team" : "box"
    s[where].push(m)
    return where
}

function giveXp(s, xp, dex, ms, events) {
    const parts = Party.share(xp, s.team, s.expShare)
    const out = []
    s.team = s.team.map(function (m, i) {
        const r = Party.addXp(m, parts[i])
        const n = r.member
        if (n.level > r.from) out.push({ type: "level", uid: n.uid, species: n.species, from: r.from, to: n.level })
        Party.settle(s, n, dex, out)
        return n
    })
    for (const e of out) note(s, events, Object.assign({ t: ms }, e))
}

function wildSpecies(s, r, dex, rand) {
    if (r.id === "summit" && s.badges.length >= 8 && rand() < 1 / IDLE.legendaryOdds) {
        const legends = Routes.legendaryPool(dex)
        if (legends.length) return legends[Math.floor(rand() * legends.length)]
    }
    return pickWeighted(Routes.pool(dex, r.id), rand)
}

function tryCatch(s, species, level, dex, ms, day, rand, events) {
    const isNew = s.caught.indexOf(species) < 0
    if (s.catchRule === "off" || (s.catchRule !== "always" && !isNew)) return
    const ball = pickBall(s, isNew)
    const why = !ball ? "balls" : (s.team.length >= Party.PACE.teamSize && s.box.length >= IDLE.boxMax ? "box" : "")
    if (why) {
        if (!toldWithin(s, "noThrow", why, ms)) note(s, events, { t: ms, type: "noThrow", why: why, species: species })
        return
    }
    s.bag[ball]--
    if (s.bag[ball] <= 0) delete s.bag[ball]
    if (rand() >= catchChance(captureRate(dex, species), ball)) {
        note(s, events, { t: ms, type: "fled", species: species, ball: ball })
        return
    }
    const m = Party.member(s.nextUid++, species, { shiny: rand() < 1 / IDLE.wildShiny, nature: pickNature(rand) }, day)
    m.level = level
    const where = place(s, m)
    Party.addCaught(s, species)
    note(s, events, { t: ms, type: "caught", uid: m.uid, species: species, level: level, shiny: m.shiny, ball: ball, where: where })
}

function encounter(s, r, dex, ms, day, rand, events) {
    const species = wildSpecies(s, r, dex, rand)
    if (!species) return
    const level = r.lo + Math.floor(rand() * (r.hi - r.lo + 1))
    Party.addSeen(s, species)
    const f = fight(s.team, species, level, dex)
    const won = rand() < f.chance
    const money = won ? level * IDLE.winMoney : 0
    note(s, events, { t: ms, type: "encounter", species: species, level: level, won: won, by: f.by, money: money })
    if (!won) return
    s.wallet += money
    giveXp(s, level * IDLE.winXp, dex, ms, events)
    findEgg(s, r, dex, ms, rand, events)
    tryCatch(s, species, level, dex, ms, day, rand, events)
}

// ---- eggs ----
// Steps an egg of `species` needs: 7200 for the commonest, up to 4× for the rarest (2–8 h at pace 1).
function eggNeed(dex, species) {
    return IDLE.eggSteps * (1 + Math.floor((255 - captureRate(dex, species)) / 64))
}
// A new egg from the base forms of the routes `routeIds` (weighted by capture rate), or null when there are none.
// Takes the next egg id from `s`. Also for the shop's egg (base forms of every unlocked route).
function newEgg(s, dex, rand, routeIds) {
    const seen = {}, list = []
    for (const id of routeIds)
        for (const p of Routes.pool(dex, id))
            if (!dex[p.id].from && !seen[p.id]) { seen[p.id] = true; list.push(p) }
    if (!list.length) return null
    list.sort(function (a, b) { return a.id - b.id })
    const species = pickWeighted(list, rand)
    return { id: s.nextEgg++, species: species, steps: 0, need: eggNeed(dex, species) }
}
// After a win: an egg 1 in 40. Up to 3 are carried; a find beyond that pays ₽ 500 instead.
function findEgg(s, r, dex, ms, rand, events) {
    if (rand() >= 1 / IDLE.eggOdds) return
    if (s.eggs.length >= IDLE.eggMax) {
        s.wallet += IDLE.eggExtra
        note(s, events, { t: ms, type: "egg", kept: false, money: IDLE.eggExtra })
        return
    }
    const egg = newEgg(s, dex, rand, [r.id])
    if (!egg) return
    s.eggs.push(egg)
    note(s, events, { t: ms, type: "egg", kept: true, id: egg.id, species: egg.species })
}
// Every egg walks `steps`; one that reaches its need hatches at Lv 5 (shiny 1 in 128) into the team or the box.
function walkEggs(s, steps, dex, ms, day, rand, events) {
    if (!s.eggs.length) return
    const left = []
    for (const egg of s.eggs) {
        egg.steps = Math.min(egg.need, egg.steps + steps)
        if (egg.steps < egg.need) { left.push(egg); continue }
        const m = Party.member(s.nextUid++, egg.species, { shiny: rand() < 1 / IDLE.eggShiny, nature: pickNature(rand) }, day)
        const where = place(s, m)
        Party.addCaught(s, egg.species)
        note(s, events, { t: ms, type: "hatched", egg: egg.id, uid: m.uid, species: egg.species, shiny: m.shiny, where: where })
    }
    s.eggs = left
}

// Simulates the whole minutes from state.lastTick to nowMs (at most 24 h). Returns the new state, the events (also
// appended to state.journal, which keeps the last 200) and how many minutes ran.
function advance(state, nowMs, dex, tzOffsetMin) {
    const s = Party.clone(state)
    const events = []
    const end = Math.floor(nowMs / IDLE.tickMs)
    let start = Math.floor((s.lastTick || 0) / IDLE.tickMs)
    if (end <= start) return { state: s, events: events, ticks: 0 }
    start = Math.max(start, end - IDLE.maxMs / IDLE.tickMs)
    const r = Routes.route(s.route) || Routes.ROUTES[0]
    const go = ready(dex) && s.team.length > 0
    for (let t = start + 1; t <= end; t++) {
        const ms = t * IDLE.tickMs
        const day = dayOf(ms, tzOffsetMin)
        const rand = rng(s.seed, t)
        walkEggs(s, Math.round(pace(s, day) * 60), dex, ms, day, rand, events)
        if (go && rand() < encounterChance(s, ms, day)) encounter(s, r, dex, ms, day, rand, events)
    }
    s.lastTick = nowMs
    if (s.journal.length > IDLE.journalMax) s.journal = s.journal.slice(s.journal.length - IDLE.journalMax)
    return { state: s, events: events, ticks: end - start }
}

// What happened since the "While you were away" row was last seen, or null when nothing did.
function summary(state) {
    const news = (state.journal || []).filter(function (j) { return j.t > (state.seenUntil || 0) })
    if (!news.length) return null
    const out = { since: news[0].t, encounters: 0, wins: 0, caught: [], money: 0, eggs: 0, hatched: [] }
    for (const j of news) {
        if (j.type === "encounter") { out.encounters++; if (j.won) out.wins++; out.money += j.money || 0 }
        else if (j.type === "caught") out.caught.push({ species: j.species, shiny: !!j.shiny })
        else if (j.type === "egg") { if (j.kept) out.eggs++; out.money += j.money || 0 }
        else if (j.type === "hatched") out.hatched.push({ species: j.species, shiny: !!j.shiny })
    }
    return out
}
