// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import { load, plain } from "../../../tests/load.mjs"

const I = load(new URL("../idle.js", import.meta.url).pathname)
const P = load(new URL("../party.js", import.meta.url).pathname)
const DEX = JSON.parse(fs.readFileSync(new URL("./fixtures/battle-dex.json", import.meta.url), "utf8"))
const MOVES = JSON.parse(fs.readFileSync(new URL("./fixtures/moves.json", import.meta.url), "utf8"))
const T0 = Date.UTC(2026, 11, 6, 0, 0, 0)
const MIN = 60000, HOUR = 60 * MIN

// A Lv 12 Pikachu walking the Meadow, with balls for the Normal types it meets.
function game(seed = 7, patch = {}) {
  const s = plain(P.newGame("2026-12-06", 0, 25, { shiny: false, nature: "Hardy" }, DEX, T0, seed).state)
  s.team[0].level = 12
  return Object.assign(s, patch)
}
const run = (s, ms, moves) => {
  const r = I.advance(s, ms, DEX, 0, moves)
  return { state: plain(r.state), events: plain(r.events), fights: plain(r.fights) }
}
const of = (events, type) => events.filter(e => e.type === type)

test("with the moves data, wild encounters are battles with stored logs", () => {
  const r = run(game(), T0 + 6 * HOUR, MOVES)
  const enc = of(r.events, "encounter")
  assert.ok(enc.length >= 5, "some encounters")
  assert.equal(r.fights.length, enc.length)
  enc.forEach((e, i) => {
    const f = r.fights[i]
    assert.equal(e.fight, "w" + e.t)
    assert.equal(f.id, e.fight)
    assert.equal(f.kind, "wild")
    assert.equal(f.route, "meadow")
    assert.equal(f.winner === "a", e.won)
    assert.equal(f.b[0].species, e.species)
    assert.equal(f.b[0].level, e.level)
    assert.ok(f.turns.length >= 3)
    assert.equal(e.by, 1)
  })
  const m = r.state.team[0]
  assert.equal(typeof m.hpAt, "number")                           // the team fought and healed up to now
  assert.equal(m.hpAt, T0 + 6 * HOUR)
  assert.equal(m.moves.length, 4)
})

test("the same save gives the same battles, in one piece or many", () => {
  const s = game(11)
  const one = run(s, T0 + 4 * HOUR, MOVES)
  let x = s
  const events = [], fights = []
  for (let h = 1; h <= 4; h++) { const r = run(x, T0 + h * HOUR, MOVES); x = r.state; events.push(...r.events); fights.push(...r.fights) }
  assert.deepEqual(events, one.events)
  assert.deepEqual(fights.map(f => f.turns), one.fights.map(f => f.turns))
})

test("without the data, the old roll: no fight ids, no logs", () => {
  for (const moves of [undefined, {}]) {
    const r = run(game(), T0 + 6 * HOUR, moves)
    assert.deepEqual(r.fights, [])
    for (const e of of(r.events, "encounter")) assert.equal(e.fight, undefined)
  }
  const old = I.advance(game(), T0 + 6 * HOUR, DEX, 0)
  assert.deepEqual(plain(old.events), run(game(), T0 + 6 * HOUR, undefined).events)
})

test("a fainted team rests: no encounters until half HP, noted once an hour", () => {
  const fainted = seed => {
    const s = game(seed)
    Object.assign(s.team[0], { hp: 0, fainted: true, hpAt: T0 })
    return s
  }
  // the first seed whose dice want an encounter in the first half hour
  let seed = 1, r
  for (; seed < 100; seed++) { r = run(fainted(seed), T0 + 2 * HOUR, MOVES); if (of(r.events, "resting").length) break }
  assert.ok(seed < 100)
  const rest = of(r.events, "resting")
  assert.equal(rest.length, 1)
  assert.ok(rest[0].t < T0 + 30 * MIN)
  for (const e of of(r.events, "encounter")) assert.ok(e.t >= T0 + 30 * MIN, "nobody fights before half HP")
  // told 10 minutes ago: not again
  const told = fainted(seed)
  told.journal.push({ t: T0 - 10 * MIN, type: "resting", why: "fainted" })
  assert.equal(of(run(told, T0 + 2 * HOUR, MOVES).events, "resting").length, 0)
})

test("a lost battle leaves the member fainted and notes it", () => {
  // a Lv 2 Pikachu with only Growl loses to anything in the Meadow
  const s = game(3)
  Object.assign(s.team[0], { level: 2, moves: [{ id: 45, pp: 1 }], learnedTo: 2 })
  const r = run(s, T0 + 3 * HOUR, MOVES)
  const lost = of(r.events, "encounter").filter(e => !e.won)
  assert.ok(lost.length > 0)
  assert.deepEqual(lost[0].fainted, [1])
  assert.equal(lost[0].money, 0)
})

test("a migrated member without moves gets them on the next tick, before any encounter", () => {
  const s = game()
  delete s.team[0].moves
  delete s.team[0].learnedTo
  const r = run(s, T0 + MIN, MOVES)
  assert.ok(r.state.team[0].moves.length > 0)
  assert.equal(r.state.team[0].learnedTo, 12)
  assert.equal(of(r.events, "learned").length, 0)
  const off = run(s, T0 + MIN, undefined)          // without the data nothing changes
  assert.equal(off.state.team[0].moves, undefined)
})
