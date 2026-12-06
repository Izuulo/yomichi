.pragma library
// Pokémon party: the team's tactics, set like a manager's (FM-style). state.tactics =
// { order: [uid], bench: [uid], per: { uid: { style, ban: [moveId] } }, switchBelow: 0|25|50, switchMatchup }.
// `order` is the fighting order; team members not in it go to the end (a new member joins last); benched members
// never fight; at least one member always does. Missing means the defaults. Pure: every change returns
// { state, events } or { error } and never touches its input. See docs/specs/2026-12-06-party-battles-design.md.
.import "battle.js" as Battle

var STYLES = ["aggressive", "balanced", "support"]
var SWITCH = [0, 25, 50]

function clone(x) { return JSON.parse(JSON.stringify(x)) }
function uniqInts(a) {
    const out = []
    if (Array.isArray(a)) for (const x of a) if (Number.isInteger(x) && x > 0 && out.indexOf(x) < 0) out.push(x)
    return out
}

// The stored tactics with every field checked; junk gets the default. For the save's fromText.
function read(raw) {
    const t = { order: [], bench: [], per: {}, switchBelow: 0, switchMatchup: false }
    if (!raw || typeof raw !== "object" || Array.isArray(raw)) return t
    t.order = uniqInts(raw.order)
    t.bench = uniqInts(raw.bench)
    if (raw.per && typeof raw.per === "object" && !Array.isArray(raw.per))
        for (const k in raw.per) {
            const p = raw.per[k]
            if (!/^[1-9]\d*$/.test(k) || !p || typeof p !== "object") continue
            const o = {}
            if (STYLES.indexOf(p.style) >= 0 && p.style !== "balanced") o.style = p.style
            const ban = uniqInts(p.ban)
            if (ban.length) o.ban = ban
            if (o.style || o.ban) t.per[k] = o
        }
    if (SWITCH.indexOf(raw.switchBelow) >= 0) t.switchBelow = raw.switchBelow
    t.switchMatchup = raw.switchMatchup === true
    return t
}

// The tactics against the team as it is now: uids that left are dropped, new members go to the end of the order,
// bans of moves no longer known are dropped (the last known move is never banned), and when every member is
// benched the first in order fights.
function normalize(state) {
    const t = read(state.tactics)
    const team = state.team || []
    const on = {}
    for (const m of team) on[m.uid] = m
    t.order = t.order.filter(function (u) { return on[u] })
    for (const m of team) if (t.order.indexOf(m.uid) < 0) t.order.push(m.uid)
    t.bench = t.bench.filter(function (u) { return on[u] })
    if (team.length && t.bench.length >= team.length) t.bench = t.bench.filter(function (u) { return u !== t.order[0] })
    const per = {}
    for (const k in t.per) {
        const m = on[k]
        if (!m) continue
        const known = (m.moves || []).map(function (x) { return x.id })
        let ban = (t.per[k].ban || []).filter(function (id) { return known.indexOf(id) >= 0 })
        if (known.length && ban.length >= known.length) ban = ban.filter(function (id) { return id !== known[known.length - 1] })
        const o = {}
        if (t.per[k].style) o.style = t.per[k].style
        if (ban.length) o.ban = ban
        if (o.style || o.ban) per[k] = o
    }
    t.per = per
    return t
}

// The uids that fight, in order.
function lineup(state) {
    const t = normalize(state)
    return t.order.filter(function (u) { return t.bench.indexOf(u) < 0 })
}
function styleOf(state, uid) { const p = normalize(state).per[uid]; return p && p.style ? p.style : "balanced" }
function bansOf(state, uid) { const p = normalize(state).per[uid]; return p && p.ban ? p.ban : [] }

// Can this member fight now? Not while fainted (until healed back to half) or at 0 HP.
function canFight(m) { return !m.fainted && !(typeof m.hp === "number" && m.hp <= 0) }

function onTeam(state, uid) {
    for (const m of state.team || []) if (m.uid === uid) return m
    return null
}
function done(state, t) {
    const s = clone(state)
    s.tactics = t
    return { state: s, events: [] }
}

// Puts `uid` at position `to` of the fighting order (drag, or Shift+↑↓).
function setOrder(state, uid, to) {
    if (!onTeam(state, uid)) return { error: "Not on the team" }
    const t = normalize(state)
    t.order.splice(t.order.indexOf(uid), 1)
    t.order.splice(Math.max(0, Math.min(t.order.length, Math.floor(to) || 0)), 0, uid)
    return done(state, t)
}
// Takes a member out of the lineup, or back in.
function toggleBench(state, uid) {
    if (!onTeam(state, uid)) return { error: "Not on the team" }
    const t = normalize(state)
    const i = t.bench.indexOf(uid)
    if (i >= 0) t.bench.splice(i, 1)
    else if (t.bench.length + 1 >= (state.team || []).length) return { error: "One Pokémon has to fight" }
    else t.bench.push(uid)
    return done(state, t)
}
function setStyle(state, uid, style) {
    if (!onTeam(state, uid)) return { error: "Not on the team" }
    if (STYLES.indexOf(style) < 0) return { error: "No such style" }
    const t = normalize(state)
    const p = t.per[uid] || {}
    if (style === "balanced") delete p.style; else p.style = style
    if (p.style || p.ban) t.per[uid] = p; else delete t.per[uid]
    return done(state, t)
}
function nextStyle(style) { return STYLES[(STYLES.indexOf(style) + 1) % STYLES.length] }
// Bans a known move, or allows it again. The last allowed move can't be banned.
function toggleBan(state, uid, moveId) {
    const m = onTeam(state, uid)
    if (!m) return { error: "Not on the team" }
    const known = (m.moves || []).map(function (x) { return x.id })
    if (known.indexOf(moveId) < 0) return { error: "Not a move it knows" }
    const t = normalize(state)
    const p = t.per[uid] || {}
    const ban = (p.ban || []).slice()
    const i = ban.indexOf(moveId)
    if (i >= 0) ban.splice(i, 1)
    else if (ban.length + 1 >= known.length) return { error: "One move has to stay allowed" }
    else ban.push(moveId)
    if (ban.length) p.ban = ban; else delete p.ban
    if (p.style || p.ban) t.per[uid] = p; else delete t.per[uid]
    return done(state, t)
}
// The team switches: below (0 off, 25 or 50 %) and the bad-matchup switch.
function setSwitch(state, below, matchup) {
    if (SWITCH.indexOf(below) < 0) return { error: "Switch below: 0, 25 or 50" }
    const t = normalize(state)
    t.switchBelow = below
    t.switchMatchup = !!matchup
    return done(state, t)
}

// Our side for Battle.run: the lineup members that can fight, as fighters with their style and bans.
function side(state, dex, moves) {
    const t = normalize(state)
    const fighters = []
    for (const uid of lineup(state)) {
        const m = onTeam(state, uid)
        if (!canFight(m)) continue
        const p = t.per[uid] || {}
        fighters.push(Battle.fighter(m, dex, moves, { style: p.style || "balanced", ban: p.ban || [] }))
    }
    return { kind: "you", fighters: fighters, switchBelow: t.switchBelow, switchMatchup: t.switchMatchup }
}
