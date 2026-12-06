.pragma library
// Pokémon party: one gym per route ("Meadow Gym"), of the route's first type. Its three Pokémon are always the same
// (the gym's own seed); a battle is three rounds whose dice are the minute's, so a reload replays the same result.
// Two wins give the badge (the route's id), which opens the next route; a loss closes the gym for an hour.
// See docs/specs/2026-12-05-party-idle-design.md.
.import "party.js" as Party
.import "routes.js" as Routes
.import "idle.js" as Idle

var GYM = { size: 3, levelStep: 2, lockMs: 3600000, seed: 0x67796d, salt: 0x62746c }

function index(routeId) {
    for (let i = 0; i < Routes.ROUTES.length; i++) if (Routes.ROUTES[i].id === routeId) return i
    return -1
}

// The gym's three Pokémon: from the route's pool of its first type, at the route's top level + 0, +2, +4.
function gymTeam(dex, routeId) {
    const r = Routes.route(routeId)
    if (!r) return []
    const all = Routes.pool(dex, routeId)
    let list = all.filter(function (p) { return dex[p.id].types.indexOf(r.types[0]) >= 0 })
    if (!list.length) list = all
    if (!list.length) return []
    const rand = Idle.rng(GYM.seed, index(routeId))
    const left = list.map(function (p) { return p.id })
    const out = []
    for (let i = 0; i < GYM.size; i++) {
        if (!left.length) for (const p of list) left.push(p.id)
        const id = left.splice(Math.floor(rand() * left.length), 1)[0]
        out.push({ species: id, level: r.hi + GYM.levelStep * i })
    }
    return out
}

function typesOf(dex, id) { return dex && dex[id] ? dex[id].types : [] }

// Fights the gym of `routeId` now. Each round, the best member not used yet (by level × type multiplier) meets the
// gym's next Pokémon; win chance as for wild fights. -> { state, events } or { error }.
function battle(state, routeId, nowMs, dex) {
    const r = Routes.route(routeId)
    if (!r) return { error: "No such gym" }
    if (state.badges.indexOf(r.id) >= 0) return { error: "You have the " + r.name + " Badge" }
    if (r.badges > state.badges.length) return { error: r.name + " needs " + r.badges + (r.badges === 1 ? " badge" : " badges") }
    const until = (state.gymLock || {})[r.id] || 0
    if (nowMs < until) return { error: r.name + " Gym is closed for now", until: until }
    const gym = gymTeam(dex, r.id)
    if (!gym.length || !state.team.length) return { error: "No Pokémon to fight with" }

    const s = Party.clone(state)
    const rand = Idle.rng(Idle.hash(s.seed, GYM.salt + index(r.id)), Math.floor(nowMs / Idle.IDLE.tickMs))
    const used = {}
    const rounds = []
    let wins = 0
    for (const g of gym) {
        let best = null, power = -1
        const fresh = s.team.filter(function (m) { return !used[m.uid] })
        for (const m of (fresh.length ? fresh : s.team)) {
            const p = m.level * Routes.typeMult(typesOf(dex, m.species), typesOf(dex, g.species))
            if (p > power) { power = p; best = m }
        }
        used[best.uid] = true
        const chance = Idle.winChance(power, g.level)
        const won = rand() < chance
        if (won) wins++
        rounds.push({ uid: best.uid, species: best.species, gym: g.species, level: g.level, power: power, chance: chance, won: won })
    }

    let e
    if (wins * 2 > gym.length) {
        s.badges.push(r.id)
        e = { t: nowMs, type: "badge", route: r.id, rounds: rounds }
    } else {
        s.gymLock = s.gymLock || {}
        s.gymLock[r.id] = nowMs + GYM.lockMs
        e = { t: nowMs, type: "gymLost", route: r.id, rounds: rounds, until: s.gymLock[r.id] }
    }
    s.journal.push(e)
    if (s.journal.length > Idle.IDLE.journalMax) s.journal = s.journal.slice(s.journal.length - Idle.IDLE.journalMax)
    return { state: s, events: [e] }
}
