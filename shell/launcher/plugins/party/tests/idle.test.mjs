// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import { load, plain } from "../../../tests/load.mjs"

const I = load(new URL("../idle.js", import.meta.url).pathname)
const P = load(new URL("../party.js", import.meta.url).pathname)
const R = load(new URL("../routes.js", import.meta.url).pathname)
const B = load(new URL("../box.js", import.meta.url).pathname)
const DEX = JSON.parse(fs.readFileSync(new URL("./fixtures/dex.json", import.meta.url), "utf8"))
const T0 = Date.UTC(2026, 11, 6, 0, 0, 0)
const MIN = 60000, HOUR = 60 * MIN, DAY = 24 * HOUR

function game(seed = 7, patch = {}) {
  const s = plain(P.newGame("2026-12-06", 0, 1, { shiny: false, nature: "Hardy" }, DEX, T0, seed).state)
  return Object.assign(s, patch)
}
const run = (s, ms, dex = DEX) => { const r = I.advance(s, ms, dex, 0); return { state: plain(r.state), events: plain(r.events), ticks: r.ticks } }
const of = (events, type) => events.filter(e => e.type === type)

test("rng: same seed and tick give the same numbers in [0, 1); others differ", () => {
  const a = I.rng(42, 1000), b = I.rng(42, 1000), c = I.rng(42, 1001), d = I.rng(43, 1000)
  const xs = [a(), a(), a()]
  assert.deepEqual([b(), b(), b()], xs)
  assert.notEqual(c(), xs[0])
  assert.notEqual(d(), xs[0])
  const r = I.rng(1, 2)
  let sum = 0
  for (let i = 0; i < 10000; i++) { const x = r(); assert.ok(x >= 0 && x < 1); sum += x }
  assert.ok(Math.abs(sum / 10000 - 0.5) < 0.02)
})

test("pace: 1 at rest, 1.5 at 5 contributions, 2 from 10 on", () => {
  const s = { recent: { "2026-12-06": 5, "2026-12-07": 10, "2026-12-08": 30 } }
  assert.equal(I.pace(s, "2026-12-05"), 1)
  assert.equal(I.pace(s, "2026-12-06"), 1.5)
  assert.equal(I.pace(s, "2026-12-07"), 2)
  assert.equal(I.pace(s, "2026-12-08"), 2)
  assert.equal(I.pace({}, "2026-12-08"), 1)
})

test("winChance, catchChance and pickBall", () => {
  assert.equal(I.winChance(10, 10), 0.5)
  assert.equal(I.winChance(20, 10), 0.98)
  assert.equal(I.winChance(0, 50), 0.1)
  assert.equal(I.winChance(12, 6), 0.8)
  assert.equal(I.catchChance(255, "poke"), 0.95)
  assert.ok(Math.abs(I.catchChance(45, "poke") - 45 / 255) < 1e-12)
  assert.ok(Math.abs(I.catchChance(45, "ultra") - 90 / 255) < 1e-12)
  assert.equal(I.catchChance(3, "poke"), 0.05)
  assert.equal(I.pickBall({ bag: { poke: 1, great: 2, ultra: 1 } }, true), "ultra")
  assert.equal(I.pickBall({ bag: { poke: 1, great: 2 } }, true), "great")
  assert.equal(I.pickBall({ bag: { poke: 1, great: 2 } }, false), "poke")
  assert.equal(I.pickBall({ bag: { great: 2 } }, false), "")
  assert.equal(I.pickBall({ bag: {} }, true), "")
})

test("fight: the best member by level × type multiplier", () => {
  const team = [{ uid: 1, species: 161, level: 10 }, { uid: 2, species: 1, level: 6 }]
  const vsWater = plain(I.fight(team, 129, 10, DEX))          // grass Bulbasaur 6 × 2 = 12 beats Sentret 10
  assert.deepEqual(vsWater, { power: 12, chance: 0.6, by: 2 })
  const vsGhost = plain(I.fight([{ uid: 1, species: 161, level: 10 }], 92, 10, DEX))
  assert.equal(vsGhost.power, 0)
  assert.equal(vsGhost.chance, 0.1)
})

test("advance is deterministic and splitting the time changes nothing", () => {
  const s = game()
  const a = run(s, T0 + 12 * HOUR)
  const b = run(s, T0 + 12 * HOUR)
  assert.deepEqual(a, b)
  const half = run(s, T0 + 6 * HOUR + 30 * 1000)
  const whole = run(half.state, T0 + 12 * HOUR)
  assert.deepEqual(whole.state, a.state)
  assert.deepEqual(half.events.concat(whole.events), a.events)
  assert.ok(a.events.length > 0)
})

test("a second advance to the same minute does nothing", () => {
  const a = run(game(), T0 + HOUR)
  const b = run(a.state, T0 + HOUR + 20 * 1000)
  assert.equal(b.ticks, 0)
  assert.deepEqual(b.events, [])
  const back = run(a.state, T0)
  assert.equal(back.ticks, 0)
  assert.equal(back.state.lastTick, T0 + HOUR)
})

test("more than 24 h simulates only the last 1440 minutes", () => {
  const r = run(game(), T0 + 3 * DAY)
  assert.equal(r.ticks, 1440)
  assert.equal(r.state.lastTick, T0 + 3 * DAY)
  assert.ok(r.events.every(e => e.t > T0 + 2 * DAY))
})

test("a day at pace 1 has about 48 encounters; pace 2 and a lure about double", () => {
  for (const seed of [1, 2, 3, 99]) {
    const rest = of(run(game(seed), T0 + DAY).events, "encounter").length
    assert.ok(rest >= 25 && rest <= 75, "rest " + rest)
    const busy = of(run(game(seed, { recent: { "2026-12-06": 12 } }), T0 + DAY).events, "encounter").length
    assert.ok(busy >= 65 && busy <= 130, "busy " + busy)
    const lure = of(run(game(seed, { lureUntil: T0 + DAY + 1 }), T0 + DAY).events, "encounter").length
    assert.ok(lure >= 65 && lure <= 130, "lure " + lure)
  }
  const s = game(1, { lureUntil: T0 + HOUR })
  assert.equal(I.encounterChance(s, T0 + 30 * MIN, "2026-12-06"), 2 / 30)
  assert.equal(I.encounterChance(s, T0 + HOUR, "2026-12-06"), 1 / 30)
})

test("encounters are meadow species at meadow levels and become seen", () => {
  const r = run(game(), T0 + DAY)
  const pool = plain(R.pool(DEX, "meadow")).map(p => p.id)
  for (const e of of(r.events, "encounter")) {
    assert.ok(pool.includes(e.species), "species " + e.species)
    assert.ok(e.level >= 3 && e.level <= 8)
    assert.ok(r.state.seen.includes(e.species))
  }
})

test("a win pays ₽ wild level × 3 and XP; a loss pays nothing", () => {
  const s = game(5, { catchRule: "off" })
  const r = run(s, T0 + DAY)
  const enc = of(r.events, "encounter")
  const wins = enc.filter(e => e.won), losses = enc.filter(e => !e.won)
  assert.ok(wins.length > 0 && losses.length > 0)
  for (const e of wins) assert.equal(e.money, e.level * 3)
  for (const e of losses) assert.equal(e.money, 0)
  assert.equal(r.state.wallet, s.wallet + wins.reduce((n, e) => n + e.money, 0))
  const lead = r.state.team[0]
  assert.ok(lead.level > 5 || lead.xp > 0)
})

test("XP from wins levels up and evolves through settle", () => {
  const s = game(5, { catchRule: "off" })
  s.team[0].level = 15; s.team[0].xp = P.levelCost(15) - 1
  const r = run(s, T0 + DAY)
  assert.equal(r.state.team[0].species, 2)
  assert.ok(of(r.events, "level").length >= 1)
  assert.deepEqual(of(r.events, "evolved").map(e => [e.from, e.to]), [[1, 2]])
  assert.ok(r.state.caught.includes(2))
})

test("catch rule off never throws", () => {
  const r = run(game(3, { catchRule: "off" }), T0 + DAY)
  assert.equal(of(r.events, "caught").length + of(r.events, "fled").length, 0)
  assert.deepEqual(r.state.bag, { poke: 5 })
})

test("catch rule new throws only at species not caught yet; balls are used up", () => {
  const pool = plain(R.pool(DEX, "meadow")).map(p => p.id)
  const all = run(game(3, { caught: pool.slice(), seen: pool.slice() }), T0 + DAY)
  assert.equal(of(all.events, "caught").length + of(all.events, "fled").length, 0)
  assert.deepEqual(all.state.bag, { poke: 5 })

  const r = run(game(3, { bag: { poke: 50 } }), T0 + DAY)
  const throws = of(r.events, "caught").concat(of(r.events, "fled"))
  assert.ok(of(r.events, "caught").length > 0)
  assert.equal(r.state.bag.poke, 50 - throws.length)
  const caughtSoFar = new Set([1])
  for (const e of r.events) {
    if (e.type === "caught" || e.type === "fled") assert.ok(!caughtSoFar.has(e.species), "threw at caught " + e.species)
    if (e.type === "caught") caughtSoFar.add(e.species)
  }
})

test("catch rule always throws Poké Balls at known species too; new ones get the best ball", () => {
  const pool = plain(R.pool(DEX, "meadow")).map(p => p.id)
  const r = run(game(3, { catchRule: "always", caught: pool.slice(), seen: pool.slice(), bag: { poke: 40, ultra: 3 } }), T0 + DAY)
  const throws = of(r.events, "caught").concat(of(r.events, "fled"))
  assert.ok(throws.length > 0)
  assert.ok(throws.every(e => e.ball === "poke"))
  assert.equal(r.state.bag.ultra, 3)
  const n = run(game(3, { bag: { poke: 5, ultra: 1 } }), T0 + DAY)
  const first = n.events.find(e => e.type === "caught" || e.type === "fled")
  assert.equal(first.ball, "ultra")
})

test("caught Pokémon come at the wild level, go to the team, then the box", () => {
  const s = game(3, { catchRule: "always", bag: { poke: 200 } })
  const r = run(s, T0 + DAY)
  const caught = of(r.events, "caught")
  assert.ok(caught.length >= 6, "caught " + caught.length)
  assert.deepEqual(caught.slice(0, 5).map(e => e.where), ["team", "team", "team", "team", "team"])
  assert.ok(caught.slice(5).every(e => e.where === "box"))
  assert.equal(r.state.team.length, 6)
  assert.equal(B.count(r.state), caught.length + of(r.events, "hatched").length - 5)
  for (const e of caught) {
    const f = plain(P.find(r.state, e.uid))
    const m = P.at(r.state, f)
    assert.ok(m, "member " + e.uid)
    assert.equal(m.species, e.species)
    assert.ok(Object.keys(P.NATURES).includes(m.nature))
    assert.deepEqual(m.met, { how: "caught", route: "meadow", level: e.level, date: "2026-12-06" })
    if (e.where === "box") assert.equal(e.box, f.box)
    else assert.equal(e.box, undefined)
  }
  const first = r.state.team[1]
  assert.equal(first.level, caught[0].level)
  assert.ok(r.state.caught.includes(caught[0].species))
})

test("no balls: no throw, and the journal says why once per hour", () => {
  const r = run(game(3, { bag: {} }), T0 + DAY)
  assert.equal(of(r.events, "caught").length + of(r.events, "fled").length, 0)
  const told = of(r.events, "noThrow")
  assert.ok(told.length > 0)
  assert.ok(told.every(e => e.why === "balls"))
  for (let i = 1; i < told.length; i++) assert.ok(told[i].t - told[i - 1].t >= HOUR)
})

test("box full: no throw", () => {
  const s = game(3, { catchRule: "always", bag: { poke: 50 } })
  const mk = uid => ({ uid, species: 161, nickname: "", level: 5, xp: 0, shiny: false, nature: "Hardy", joined: "2026-12-06", waiting: false })
  for (let i = 0; i < 5; i++) s.team.push(mk(100 + i))
  for (let b = 0; b < 32; b++) for (let i = 0; i < 30; i++) s.boxes[b][i] = mk(200 + b * 30 + i)
  const r = run(s, T0 + DAY)
  assert.equal(of(r.events, "caught").length, 0)
  assert.ok(of(r.events, "noThrow").every(e => e.why === "box"))
  assert.equal(r.state.bag.poke, 50)
})

// The fixture dex with an EV yield of 1 HP and 2 Speed on every species.
const EVDEX = Object.fromEntries(Object.entries(DEX).map(([k, v]) => [k, { ...v, evYield: { hp: 1, spe: 2 } }]))

test("a win gives the wild species' EV yield to the one that fought", () => {
  const s = game(3, { catchRule: "off" })
  s.team.push({ ...s.team[0], uid: s.nextUid++, species: 161, level: 30 })
  const r = run(s, T0 + DAY, EVDEX)
  const wins = of(r.events, "encounter").filter(e => e.won)
  assert.ok(wins.length > 0)
  for (const m of r.state.team) {
    const n = wins.filter(e => e.by === m.uid).length
    assert.deepEqual(m.evs, { hp: n, atk: 0, def: 0, spa: 0, spd: 0, spe: 2 * n }, "uid " + m.uid)
  }
  const none = run(s, T0 + DAY)
  assert.ok(none.state.team.every(m => m.evs.hp === 0))
})

test("with Exp. Share every team member gets the EVs", () => {
  const s = game(3, { catchRule: "off", expShare: true })
  s.team.push({ ...s.team[0], uid: s.nextUid++, species: 161, level: 30 })
  const r = run(s, T0 + DAY, EVDEX)
  const n = of(r.events, "encounter").filter(e => e.won).length
  assert.ok(n > 0)
  for (const m of r.state.team.filter(m => m.uid <= 2))   // later ones (hatched) joined midway
    assert.deepEqual(m.evs, { hp: n, atk: 0, def: 0, spa: 0, spd: 0, spe: 2 * n })
})

test("the journal keeps the last 200 entries", () => {
  const old = Array.from({ length: 199 }, (_, i) => ({ t: T0 - 1000 + i, type: "encounter", species: 161, won: false }))
  const r = run(game(3, { journal: old }), T0 + DAY)
  assert.equal(r.state.journal.length, 200)
  assert.deepEqual(r.state.journal.at(-1), r.events.at(-1))
})

test("no catch rates in the dex (before the top-up): nobody is met", () => {
  const dex = JSON.parse(JSON.stringify(DEX))
  for (const k in dex) delete dex[k].captureRate
  const r = run(game(), T0 + DAY, dex)
  assert.equal(of(r.events, "encounter").length, 0)
  assert.equal(r.ticks, 1440)
})

test("summary counts what happened after seenUntil", () => {
  assert.equal(I.summary(game()), null)
  const r = run(game(3), T0 + DAY)
  const s = plain(I.summary(r.state))
  const enc = of(r.events, "encounter")
  assert.equal(s.encounters, enc.length)
  assert.equal(s.wins, enc.filter(e => e.won).length)
  assert.equal(s.money, enc.reduce((n, e) => n + e.money, 0) + of(r.events, "egg").reduce((n, e) => n + (e.money || 0), 0))
  assert.deepEqual(s.caught, of(r.events, "caught").map(e => ({ species: e.species, shiny: e.shiny })))
  assert.equal(s.since, r.events[0].t)
  assert.equal(I.summary(Object.assign({}, r.state, { seenUntil: T0 + DAY })), null)
})
