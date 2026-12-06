// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import { load, plain } from "../../../tests/load.mjs"

const G = load(new URL("../gym.js", import.meta.url).pathname)
const P = load(new URL("../party.js", import.meta.url).pathname)
const DEX = JSON.parse(fs.readFileSync(new URL("./fixtures/battle-dex.json", import.meta.url), "utf8"))
const MOVES = JSON.parse(fs.readFileSync(new URL("./fixtures/moves.json", import.meta.url), "utf8"))
const T0 = Date.UTC(2026, 11, 6, 12, 0, 0)

function game(level, patch = {}) {
  const s = plain(P.newGame("2026-12-06", 0, 25, { shiny: false, nature: "Hardy" }, DEX, T0, 9).state)
  s.team[0].level = level
  return Object.assign(s, patch)
}
const fight = (s, now = T0) => plain(G.battle(s, "meadow", now, DEX, MOVES))

test("a gym is one battle: the lineup against the gym's three, logged", () => {
  const r = fight(game(30))
  assert.equal(r.error, undefined)
  const e = r.events[0]
  assert.equal(e.type, "badge")
  assert.equal(e.fight, "g" + T0)
  assert.equal(r.fight.id, e.fight)
  assert.equal(r.fight.kind, "gym")
  assert.equal(r.fight.winner, "a")
  assert.deepEqual(r.fight.b.map(f => f.species), plain(G.gymTeam(DEX, "meadow")).map(g => g.species))
  assert.deepEqual(e.rounds.map(x => x.won), [true, true, true])
  for (const x of e.rounds) { assert.equal(x.uid, 1); assert.equal(x.species, 25) }
  assert.deepEqual(r.state.badges, ["meadow"])
  assert.equal(r.state.journal.at(-1).fight, e.fight)
})

test("the team heals fully first, and leaves the gym tired", () => {
  const s = game(30)
  Object.assign(s.team[0], { hp: 0.1, status: "par", statusAt: T0 - 1000, hpAt: T0 - 1000 })
  const r = fight(s)
  assert.equal(r.fight.a[0].hp, r.fight.a[0].maxHp)                 // started full
  assert.equal(r.fight.a[0].status, "")
  const m = r.state.team[0]
  assert.equal(m.hpAt, T0)
  assert.ok(m.hp === undefined || m.hp <= 1)
  assert.ok(m.moves.some(x => x.pp < 1), "PP was used")
})

test("a lost gym closes for an hour and leaves the loser fainted", () => {
  const s = game(3)
  Object.assign(s.team[0], { moves: [{ id: 45, pp: 1 }], learnedTo: 3 })
  const r = fight(s)
  const e = r.events[0]
  assert.equal(e.type, "gymLost")
  assert.equal(e.until, T0 + 3600000)
  assert.equal(r.fight.winner, "b")
  assert.equal(r.state.team[0].fainted, true)
  assert.equal(e.rounds[0].won, false)
})

test("the same minute gives the same battle; without the data, the old rounds", () => {
  const s = game(14)
  assert.deepEqual(fight(s), fight(s))
  const old = plain(G.battle(s, "meadow", T0, DEX))
  assert.equal(old.fight, null)
  assert.equal(old.events[0].fight, undefined)
  assert.equal(typeof old.events[0].rounds[0].chance, "number")
})
