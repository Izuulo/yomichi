// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import { load, plain } from "../../../tests/load.mjs"

const I = load(new URL("../idle.js", import.meta.url).pathname)
const T0 = Date.UTC(2026, 11, 6, 12, 0, 0)
const MIN = 60000
const close = (a, b) => assert.ok(Math.abs(a - b) < 1e-9, `${a} ≉ ${b}`)
const heal = (m, ms) => { const c = plain(m); I.heal(c, ms); return c }

test("heal: nothing to do for a member that never fought", () => {
  const m = { uid: 1, moves: [{ id: 84, pp: 1 }] }
  assert.deepEqual(heal(m, T0), m)
})

test("heal: HP and PP rise linearly, full in an hour, and stay fractional", () => {
  const m = { uid: 1, hp: 0.2, hpAt: T0, moves: [{ id: 84, pp: 0 }, { id: 45, pp: 0.9 }] }
  const h = heal(m, T0 + 30 * MIN)
  close(h.hp, 0.7)
  close(h.moves[0].pp, 0.5)
  assert.equal(h.moves[1].pp, 1)
  assert.equal(h.hpAt, T0 + 30 * MIN)
  const again = heal(heal(h, T0 + 33 * MIN), T0 + 36 * MIN)        // pieces add up
  close(again.hp, 0.8)
  const full = heal(m, T0 + 60 * MIN)
  assert.equal(full.hp, undefined)                                  // full: the field goes
  assert.deepEqual(full.moves.map(x => x.pp), [1, 1])
  assert.equal(heal(m, T0 - MIN).hp, 0.2)                           // time going back heals nothing
})

test("heal: a status is cured 30 minutes after the battle that gave it", () => {
  const m = { uid: 1, hp: 0.5, hpAt: T0, status: "brn", statusAt: T0 }
  assert.equal(heal(m, T0 + 29 * MIN).status, "brn")
  const h = heal(m, T0 + 30 * MIN)
  assert.equal(h.status, undefined)
  assert.equal(h.statusAt, undefined)
})

test("heal: a fainted member fights again from half its HP", () => {
  const m = { uid: 1, hp: 0, hpAt: T0, fainted: true }
  const a = heal(m, T0 + 29 * MIN)
  assert.equal(a.fainted, true)
  const b = heal(m, T0 + 30 * MIN)
  assert.equal(b.fainted, undefined)
  close(b.hp, 0.5)
})

test("healFull: full HP and PP, no status, at once", () => {
  const m = { uid: 1, hp: 0, hpAt: T0, fainted: true, status: "slp", statusAt: T0, moves: [{ id: 84, pp: 0 }] }
  const c = plain(m)
  I.healFull(c, T0 + MIN)
  assert.deepEqual(plain(c), { uid: 1, hpAt: T0 + MIN, moves: [{ id: 84, pp: 1 }] })
})
