.pragma library
// Pokémon party: every game rule as plain functions. No I/O, no clock, no dice: today's date and the dice are
// arguments, so `node --test plugins/party/tests` covers all of it. State changes return { state, events } (or
// { error }) and never touch their input. See docs/superpowers/specs/2026-12-05-party-design.md.
// Ideas from pocket-dots' poke-team (github.com/diegoMalagrida/pocket-dots); our own code.
.import "stats.js" as Stats
.import "box.js" as Box
.import "moves.js" as Moves
.import "tactics.js" as Tactics

// ---- pace: one place to tune it ----
var PACE = {
    xpPer: 10,          // XP per effective contribution
    full: 20,           // a day's first 20 contributions count in full, the rest by square root
    streakStep: 0.1,    // +10 % per day in a row after the first
    streakCap: 1.5,
    leaderShare: 0.6,   // without Exp. Share the leader takes 60 %, the others split the rest
    costBase: 300,      // level n -> n+1 costs costBase + costStep * n
    costStep: 5,
    maxLevel: 100,
    joinLevel: 5,
    shinyOdds: 64,
    nickMax: 12,
    moneyPer: 100,      // ₽ per contribution, handed out at sync like the XP
    recentDays: 3,      // days of the calendar kept in state.recent (the idle pace reads them)
    teamSize: 6
}

// The 25 natures, in roll order: each raises one stat by 10 % and lowers another (stats.js). XP is the same for all.
var NATURES = Stats.NATURES

// The team's total level -> trainer rank.
var RANKS = [[0, "Rookie"], [60, "Trainer"], [150, "Ace Trainer"], [300, "Veteran"], [450, "Elite"], [550, "Champion"]]

function effective(c) {
    c = Math.max(0, c || 0)
    return Math.min(c, PACE.full) + Math.sqrt(Math.max(0, c - PACE.full))
}
function streakMult(streak) {
    if (streak <= 1) return 1
    return Math.min(PACE.streakCap, 1 + PACE.streakStep * (streak - 1))
}
function dayXp(c, streak) { return c > 0 ? PACE.xpPer * effective(c) * streakMult(streak) : 0 }
function levelCost(n) { return PACE.costBase + PACE.costStep * n }

// ---- dates: "YYYY-MM-DD" strings, compared as text ----
function addDays(date, n) {
    const p = date.split("-").map(Number)
    return new Date(Date.UTC(p[0], p[1] - 1, p[2] + n)).toISOString().slice(0, 10)
}
function dayRange(from, to) {
    const out = []
    for (let d = from; d <= to; d = addDays(d, 1)) out.push(d)
    return out
}

// All XP and contributions earned from `start` to `today`. The start day's first `baseline` contributions were made
// before the team existed and don't count. Streaks run over counted days.
function earned(days, start, baseline, today) {
    let xp = 0, contributions = 0, streak = 0
    for (const d of dayRange(start, today)) {
        let c = days[d] || 0
        if (d === start) c = Math.max(0, c - baseline)
        streak = c > 0 ? streak + 1 : 0
        xp += dayXp(c, streak)
        contributions += c
    }
    return { xp: Math.floor(xp + 1e-9), contributions: contributions }
}

// Days in a row with contributions, ending today (or yesterday while today has none yet).
function currentStreak(days, start, today) {
    let d = (days[today] || 0) > 0 ? today : addDays(today, -1)
    let n = 0
    while (d >= start && (days[d] || 0) > 0) { n++; d = addDays(d, -1) }
    return n
}

function rank(totalLevel) {
    let r = RANKS[0][1]
    for (const k of RANKS) if (totalLevel >= k[0]) r = k[1]
    return r
}
function teamLevel(state) {
    return state.team.reduce(function (s, m) { return s + m.level }, 0)
}

// ---- members ----
function clone(x) { return JSON.parse(JSON.stringify(x)) }
function speciesName(dex, id) { return dex && dex[id] ? dex[id].name : "#" + id }
function displayName(member, dex) { return member.nickname || speciesName(dex, member.species) }

// dice: a function giving numbers in [0, 1). Two calls: shiny, then nature.
function roll(rand) {
    const shiny = rand() < 1 / PACE.shinyOdds
    const names = Object.keys(NATURES)
    return { shiny: shiny, nature: names[Math.min(names.length - 1, Math.floor(rand() * names.length))] }
}

function joinError(species, dex) {
    const e = dex ? dex[species] : null
    if (!e) return "Unknown Pokémon"
    if (e.from) return e.name + " evolves from " + speciesName(dex, e.from)
    return ""
}

// Seen: met in any way (encounters, the Pokédex record). Caught: owned at some point. Caught implies seen.
function addSeen(state, species) {
    if (state.seen.indexOf(species) < 0) state.seen.push(species)
}
function addCaught(state, species) {
    addSeen(state, species)
    if (state.caught.indexOf(species) < 0) state.caught.push(species)
}

// A new member. `met` ({ how, route, level, date }) is where and when it was met; `seed` (the save's) gives its IVs.
function member(uid, species, dice, today, met, seed) {
    const m = { uid: uid, species: species, nickname: "", level: PACE.joinLevel, xp: 0, shiny: !!dice.shiny,
                nature: dice.nature, joined: today, waiting: false, ivs: Stats.ivs((seed || 0) >>> 0, uid),
                evs: Stats.zeroEvs() }
    if (met) m.met = met
    return m
}

// Puts a new member in the team while it has room, else in the first free box slot (in place). Returns the
// event's place ({ where: "team" } or { where: "box", box }), or null when the boxes are full.
function place(s, m, fromBox) {
    if (s.team.length < PACE.teamSize) { s.team.push(m); return { where: "team" } }
    const f = Box.put(s, m, fromBox)
    return f ? { where: "box", box: f.box } : null
}

// The idle game's fields (save v2) and what a new or migrated save starts with. `contributions` already counted
// don't pay Pokédollars.
function v2Defaults(nowMs, seed, contributions) {
    return { wallet: 1000, bag: { poke: 5 }, seen: [], caught: [], route: "meadow", catchRule: "new",
             lastTick: nowMs || 0, seed: seed >>> 0, recent: {}, moneyHanded: (contributions || 0) * 100,
             eggs: [], nextEgg: 1, journal: [], seenUntil: nowMs || 0, badges: [], gymLock: {}, lureUntil: 0 }
}

// A new game: the team is formed today, and today's contributions so far (`baseline`) don't count.
function newGame(today, baseline, species, dice, dex, nowMs, seed) {
    const err = joinError(species, dex)
    if (err) return { error: err }
    const state = Object.assign({
        version: 4, start: today, baseline: Math.max(0, baseline || 0),
        xpHanded: 0, contributions: 0, expShare: false, nextUid: 2,
        lastSync: "", lastError: "",
        team: [member(1, species, dice, today, { how: "starter", route: "", level: PACE.joinLevel, date: today },
                     seed)],
        boxes: Box.emptyBoxes()
    }, v2Defaults(nowMs, seed, 0))
    addCaught(state, species)
    return { state: state, events: [{ type: "joined", uid: 1, species: species, shiny: !!dice.shiny, where: "team" }] }
}

function join(state, species, dex, dice, today) {
    const err = joinError(species, dex)
    if (err) return { error: err }
    const s = clone(state)
    const m = member(s.nextUid++, species, dice, today,
                     { how: "joined", route: "", level: PACE.joinLevel, date: today }, s.seed)
    const p = place(s, m)
    if (!p) return { error: "The boxes are full" }
    addCaught(s, species)
    return { state: s, events: [Object.assign({ type: "joined", uid: m.uid, species: species, shiny: m.shiny }, p)] }
}

// Adds XP, levelling up as far as it goes. Returns the new member and its old level.
function addXp(m, xp) {
    const n = Object.assign({}, m)
    const from = n.level
    n.xp += Math.max(0, Math.floor(xp))
    while (n.level < PACE.maxLevel && n.xp >= levelCost(n.level)) { n.xp -= levelCost(n.level); n.level++ }
    if (n.level >= PACE.maxLevel) n.xp = 0
    return { member: n, from: from }
}

// Stone evolutions ("thunder-stone") don't go by level: with that stone in the bag they're open at any level.
function isStone(how) { return /-stone$/.test(how || "") }

// The evolutions this member can take: those whose level it reached, and stone ones whose stone is in `bag`.
function choices(m, dex, bag) {
    const e = dex ? dex[m.species] : null
    if (!e || !e.evolves) return []
    return e.evolves.filter(function (v) {
        return isStone(v.how) ? !!(bag && bag[v.how] > 0) : m.level >= v.level
    })
}

// Evolves single-way members that reached the level (again and again: 15 -> 33 passes two stages) and marks
// branched ones as waiting. Never takes a stone evolution (choices without a bag). Changes `m`, `s.seen` and
// `s.caught`, pushes events.
function settle(s, m, dex, events) {
    Moves.catchUp(m, dex, events)
    for (;;) {
        const e = dex ? dex[m.species] : null
        if (!e || !e.evolves || !e.evolves.length) return
        const reached = choices(m, dex)
        if (!reached.length) return
        if (e.evolves.length > 1) {
            if (!m.waiting) { m.waiting = true; events.push({ type: "canEvolve", uid: m.uid, species: m.species }) }
            return
        }
        const from = m.species
        m.species = reached[0].to
        m.waiting = false
        addCaught(s, m.species)
        events.push({ type: "evolved", uid: m.uid, from: from, to: m.species })
        Moves.onEvolve(m, dex, events)
    }
}

// How `xp` is split over the team, in team order.
function share(xp, team, expShare) {
    if (!team.length) return []
    let parts
    if (expShare || team.length === 1) {
        parts = team.map(function () { return xp / team.length })
    } else {
        const rest = xp * (1 - PACE.leaderShare) / (team.length - 1)
        parts = team.map(function (m, i) { return i === 0 ? xp * PACE.leaderShare : rest })
    }
    return parts.map(function (p) { return Math.floor(p + 1e-9) })
}

// One sync: `days` is the contribution calendar ({ date: count }) from the start day on. Hands out the XP and ₽
// earned since the last sync, levels up, evolves and reports. Counts only go up, so days that drop hand out nothing.
// `state.recent` keeps the calendar's last few days for the idle pace.
function sync(state, days, dex, today) {
    const s = clone(state)
    const events = []
    const e = earned(days, s.start, s.baseline, today)
    const gain = Math.max(0, e.xp - s.xpHanded)
    s.xpHanded = Math.max(s.xpHanded, e.xp)
    const oldRank = rank(teamLevel(s))
    s.contributions = Math.max(s.contributions, e.contributions)

    const money = e.contributions * PACE.moneyPer
    const pay = Math.max(0, money - (s.moneyHanded || 0))
    s.moneyHanded = Math.max(s.moneyHanded || 0, money)
    if (pay > 0) {
        s.wallet = (s.wallet || 0) + pay
        events.push({ type: "money", amount: pay })
    }
    s.recent = {}
    for (let i = PACE.recentDays - 1; i >= 0; i--) {
        const d = addDays(today, -i)
        s.recent[d] = Math.max(0, Number(days[d]) || 0)
    }

    const parts = share(gain, s.team, s.expShare)
    s.team = s.team.map(function (m, i) {
        const r = addXp(m, parts[i])
        const n = r.member
        if (n.level > r.from) events.push({ type: "level", uid: n.uid, species: n.species, from: r.from, to: n.level })
        settle(s, n, dex, events)
        return n
    })
    const newRank = rank(teamLevel(s))
    if (newRank !== oldRank) events.push({ type: "rank", name: newRank })
    return { state: s, events: events }
}

// ---- management: each returns { state, events } or { error } ----
// Where a member is: { where: "team", index } or { where: "box", box, slot }, or null. at() reads that place.
function find(state, uid) { return Box.find(state, uid) }
function at(state, f) { return Box.at(state, f) }
// Every member: the team, then the boxes in order.
function members(state) { return (state.team || []).concat(Box.members(state)) }
// Drag and drop: to { where: "team", index } or { where: "box", box, slot } (see box.js).
function move(state, uid, target) { return Box.move(state, uid, target, PACE.teamSize) }
function setWall(state, box, wall) { return Box.setWall(state, box, wall) }

// Takes one of choices(m, dex, state.bag); a stone evolution uses the stone.
function evolve(state, uid, to, dex) {
    const f = find(state, uid)
    if (!f) return { error: "No such Pokémon" }
    const s = clone(state)
    const m = at(s, f)
    const c = choices(m, dex, s.bag).filter(function (c) { return c.to === to })[0]
    if (!c) return { error: speciesName(dex, m.species) + " can't evolve into that" }
    if (isStone(c.how)) {
        s.bag[c.how]--
        if (s.bag[c.how] <= 0) delete s.bag[c.how]
    }
    const events = [{ type: "evolved", uid: uid, from: m.species, to: to }]
    m.species = to
    m.waiting = false
    addCaught(s, to)
    Moves.onEvolve(m, dex, events)
    settle(s, m, dex, events)
    return { state: s, events: events }
}

function moveSlot(state, uid, delta) {
    const f = find(state, uid)
    if (!f || f.where !== "team") return { error: "No such Pokémon" }
    const s = clone(state)
    const to = Math.max(0, Math.min(s.team.length - 1, f.index + delta))
    const m = s.team.splice(f.index, 1)[0]
    s.team.splice(to, 0, m)
    return { state: s, events: [] }
}

function makeLeader(state, uid) {
    const f = find(state, uid)
    if (!f || f.where !== "team") return { error: "No such Pokémon" }
    return moveSlot(state, uid, -f.index)
}

// A team member to the first free box slot from `fromBox` on (the box shown; 0 when left out).
function toBox(state, uid, fromBox) {
    const f = find(state, uid)
    if (!f || f.where !== "team") return { error: "No such Pokémon" }
    if (state.team.length <= 1) return { error: "The team needs one Pokémon" }
    const s = clone(state)
    const m = Box.take(s, f)
    if (!Box.put(s, m, fromBox || 0)) return { error: "The boxes are full" }
    return { state: s, events: [] }
}

function fromBox(state, uid) {
    const f = find(state, uid)
    if (!f || f.where !== "box") return { error: "No such Pokémon" }
    if (state.team.length >= PACE.teamSize) return { error: "The team is full" }
    const s = clone(state)
    s.team.push(Box.take(s, f))
    return { state: s, events: [] }
}

function rename(state, uid, name) {
    const f = find(state, uid)
    if (!f) return { error: "No such Pokémon" }
    const s = clone(state)
    at(s, f).nickname = String(name || "").trim().slice(0, PACE.nickMax)
    return { state: s, events: [] }
}

function setExpShare(state, on) {
    const s = clone(state)
    s.expShare = !!on
    return { state: s, events: [] }
}

// ---- GitHub and the save ----

// The GraphQL query for every day from `start` to `today`: GitHub allows at most a year per contributionsCollection,
// so each year gets its own alias (c0, c1, ...).
function contributionQuery(start, today) {
    const parts = []
    for (let from = start, i = 0; from <= today; i++) {
        let to = addDays(from, 364)
        if (to > today) to = today
        parts.push("c" + i + ': contributionsCollection(from: "' + from + 'T00:00:00Z", to: "' + to + 'T23:59:59Z") '
                   + "{ contributionCalendar { weeks { contributionDays { date contributionCount } } } }")
        from = addDays(to, 1)
    }
    return "query { viewer { " + parts.join(" ") + " } }"
}

// `gh api graphql` output -> { date: count }, or null when it isn't a calendar.
function parseCalendar(text) {
    let j
    try { j = JSON.parse(text) } catch (e) { return null }
    if (!j || j.errors || !j.data || !j.data.viewer) return null
    const days = {}
    let found = false
    for (const k in j.data.viewer) {
        const cal = j.data.viewer[k] && j.data.viewer[k].contributionCalendar
        if (!cal || !Array.isArray(cal.weeks)) continue
        found = true
        for (const w of cal.weeks)
            for (const d of (w.contributionDays || []))
                if (/^\d{4}-\d{2}-\d{2}$/.test(d.date)) days[d.date] = Math.max(0, Number(d.contributionCount) || 0)
    }
    return found ? days : null
}

function validMember(m) {
    return m && typeof m === "object" && Number.isInteger(m.uid) && Number.isInteger(m.species) && m.species > 0
        && Number.isInteger(m.level) && m.level >= 1 && m.level <= PACE.maxLevel && typeof m.xp === "number"
}
var MET_HOW = ["starter", "caught", "hatched", "bought", "joined", "cheat"]
var STATUSES = ["", "brn", "psn", "tox", "par", "slp", "frz"]
function isShare(x) { return typeof x === "number" && x >= 0 && x <= 1 }   // (share() is the XP split)
function validMoves(a) {
    return Array.isArray(a) && a.length <= 4 && a.every(function (x) {
        return x && Number.isInteger(x.id) && x.id > 0 && isShare(x.pp) })
}
// The battle fields (save v4) that are good; missing means full HP and PP, no status.
function battleFields(m, out) {
    if (validMoves(m.moves)) {
        out.moves = m.moves.map(function (x) { return { id: x.id, pp: x.pp } })
        if (Number.isInteger(m.learnedTo) && m.learnedTo > 0) out.learnedTo = m.learnedTo
    }
    if (isShare(m.hp)) out.hp = m.hp
    if (STATUSES.indexOf(m.status) > 0) out.status = m.status
    if (typeof m.statusAt === "number" && m.statusAt > 0) out.statusAt = m.statusAt
    if (typeof m.hpAt === "number" && m.hpAt > 0) out.hpAt = m.hpAt
    if (m.fainted === true) out.fainted = true
    return out
}
function sixInts(o, max) {
    if (!o || typeof o !== "object" || Array.isArray(o)) return false
    return Stats.KEYS.every(function (k) { return Number.isInteger(o[k]) && o[k] >= 0 && o[k] <= max })
}
function pick6(o) { const out = {}; for (const k of Stats.KEYS) out[k] = o[k]; return out }
function validMet(x) {
    return x && typeof x === "object" && MET_HOW.indexOf(x.how) >= 0 && typeof x.route === "string"
        && Number.isInteger(x.level) && typeof x.date === "string"
}
// A checked member from a save: good IVs and EVs are kept, bad ones are rolled from `seed` / zeroed; bad `met` goes.
function fillMember(m, seed) {
    const out = { uid: m.uid, species: m.species, nickname: typeof m.nickname === "string" ? m.nickname : "",
                  level: m.level, xp: Math.max(0, m.xp), shiny: !!m.shiny,
                  nature: NATURES.hasOwnProperty(m.nature) ? m.nature : "Hardy",
                  joined: typeof m.joined === "string" ? m.joined : "", waiting: !!m.waiting,
                  ivs: sixInts(m.ivs, Stats.IV_MAX) ? pick6(m.ivs) : Stats.ivs((seed || 0) >>> 0, m.uid),
                  evs: sixInts(m.evs, Stats.EV_MAX) && Stats.evTotal(m.evs) <= Stats.EV_TOTAL ? pick6(m.evs) : Stats.zeroEvs() }
    if (validMet(m.met)) out.met = { how: m.met.how, route: m.met.route, level: m.met.level, date: m.met.date }
    battleFields(m, out)
    return out
}

function ints(a) { return Array.isArray(a) ? a.filter(function (x) { return Number.isInteger(x) && x > 0 }) : [] }
function num(x, dflt) { return typeof x === "number" && isFinite(x) ? x : dflt }
function validEgg(e) {
    return e && typeof e === "object" && Number.isInteger(e.id) && Number.isInteger(e.species) && e.species > 0
        && typeof e.steps === "number" && typeof e.need === "number" && e.need > 0
}

// The v2 fields of `raw` (a v2 save), each checked; junk gets the default.
function readV2(raw, d) {
    const bag = {}
    if (raw.bag && typeof raw.bag === "object" && !Array.isArray(raw.bag))
        for (const k in raw.bag) if (Number.isInteger(raw.bag[k]) && raw.bag[k] > 0) bag[k] = raw.bag[k]
    const map = function (x, ok) {
        const out = {}
        if (x && typeof x === "object" && !Array.isArray(x)) for (const k in x) if (ok(x[k])) out[k] = x[k]
        return out
    }
    const isNum = function (v) { return typeof v === "number" && isFinite(v) && v >= 0 }
    return {
        wallet: Math.max(0, Math.floor(num(raw.wallet, d.wallet))), bag: bag,
        seen: ints(raw.seen), caught: ints(raw.caught),
        route: typeof raw.route === "string" && /^[a-z-]+$/.test(raw.route) ? raw.route : d.route,
        catchRule: ["new", "always", "off"].indexOf(raw.catchRule) >= 0 ? raw.catchRule : d.catchRule,
        lastTick: num(raw.lastTick, d.lastTick), seed: Number.isInteger(raw.seed) ? raw.seed >>> 0 : d.seed,
        recent: map(raw.recent, isNum), moneyHanded: Math.max(0, num(raw.moneyHanded, d.moneyHanded)),
        eggs: Array.isArray(raw.eggs) ? raw.eggs.filter(validEgg) : [],
        nextEgg: Math.max(1, Math.floor(num(raw.nextEgg, 1))),
        journal: Array.isArray(raw.journal) ? raw.journal.filter(function (j) { return j && typeof j === "object" && typeof j.type === "string" }) : [],
        seenUntil: num(raw.seenUntil, d.seenUntil),
        badges: Array.isArray(raw.badges) ? raw.badges.filter(function (b) { return typeof b === "string" }) : [],
        gymLock: map(raw.gymLock, isNum), lureUntil: num(raw.lureUntil, 0)
    }
}

// The save's text -> { status, state, migrated }. status: "empty" (no game yet), "ok", "newer" (a later version
// wrote it: show it, never write it) or "broken" (state null). `today` clamps a start date in the future. A
// v1 or v2 save is migrated to v3 (`migrated` true): its `box` list fills the 32 boxes in order. A v1 save also gets
// the v2 fields: `nowMs` starts the idle clock (no backlog), `seed` the dice.
function fromText(text, today, nowMs, seed) {
    if (!text || !String(text).trim()) return { status: "empty", state: null, migrated: false }
    let raw
    try { raw = JSON.parse(text) } catch (e) { return { status: "broken", state: null } }
    if (!raw || typeof raw !== "object" || Array.isArray(raw)) return { status: "broken", state: null }
    if (!/^\d{4}-\d{2}-\d{2}$/.test(raw.start || "")) return { status: "broken", state: null }
    if (!Array.isArray(raw.team) || !raw.team.length || !raw.team.every(validMember)) return { status: "broken", state: null }
    const version = Number(raw.version) || 1
    const contributions = Math.max(0, Number(raw.contributions) || 0)
    const s = {
        version: 4, start: today && raw.start > today ? today : raw.start,
        baseline: Math.max(0, Number(raw.baseline) || 0),
        xpHanded: Math.max(0, Number(raw.xpHanded) || 0),
        contributions: contributions,
        expShare: !!raw.expShare,
        nextUid: 1,
        lastSync: typeof raw.lastSync === "string" ? raw.lastSync : "",
        lastError: typeof raw.lastError === "string" ? raw.lastError : ""
    }
    const d = v2Defaults(nowMs, seed, contributions)
    Object.assign(s, version >= 2 ? readV2(raw, d) : d)
    if (raw.tactics !== undefined) s.tactics = Tactics.read(raw.tactics)
    // Members after the seed: a member without IVs gets them from the save's own seed, so every load agrees.
    const fill = function (m) { return fillMember(m, s.seed) }
    s.team = raw.team.map(fill)
    const seen = {}
    for (const m of s.team) seen[m.uid] = true
    if (version >= 3) {
        s.boxes = Box.read(raw.boxes, validMember, fill, seen)
    } else {
        const list = []
        for (const m of Array.isArray(raw.box) ? raw.box : [])
            if (validMember(m) && !seen[m.uid]) { seen[m.uid] = true; list.push(fill(m)) }
        s.boxes = Box.fromList(list)
    }
    if (Array.isArray(raw.boxWalls) && raw.boxWalls.length === Box.BOXES && raw.boxWalls.every(function (w) {
            return Number.isInteger(w) && w >= 0 && w < Box.WALLS }))
        s.boxWalls = raw.boxWalls.slice()
    const all = members(s)
    s.nextUid = Math.max(Number(raw.nextUid) || 0, 1 + Math.max.apply(null, all.map(function (m) { return m.uid })))
    if (version < 2) for (const id of ints(raw.owned)) addCaught(s, id)
    for (const id of s.caught.slice()) addSeen(s, id)
    for (const m of all) addCaught(s, m.species)
    return { status: version > 4 ? "newer" : "ok", state: s, migrated: version < 4 }
}

// The active save (the party-slot file's text): only "test" means the test save, anything else the real one.
function parseSlot(text) {
    return String(text === null || text === undefined ? "" : text).trim() === "test" ? "test" : "real"
}
// The file of a slot: the real save's own path, or party-test.json next to it (never the real path itself).
function slotPath(realPath, slot) {
    if (slot !== "test") return realPath
    const dir = realPath.slice(0, realPath.lastIndexOf("/"))
    const p = dir + "/party-test.json"
    return p === realPath ? dir + "/party-test-2.json" : p
}
