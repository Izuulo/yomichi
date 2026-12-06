// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import { load, plain } from "../../../tests/load.mjs"

const P = load(new URL("../party.js", import.meta.url).pathname)
const DEX = JSON.parse(fs.readFileSync(new URL("./fixtures/battle-dex.json", import.meta.url), "utf8"))
const NOW = Date.UTC(2026, 11, 6, 12, 0, 0)
const read = raw => P.fromText(JSON.stringify(raw), "2026-12-06", NOW, 5)
const base = team => ({ version: 3, start: "2026-12-05", baseline: 0, xpHanded: 0, contributions: 0, expShare: false,
  nextUid: 9, lastSync: "", lastError: "", team, boxes: [], wallet: 0, bag: {}, seen: [], caught: [], route: "meadow",
  catchRule: "new", lastTick: NOW, seed: 77, recent: {}, moneyHanded: 0, eggs: [], nextEgg: 1, journal: [],
  seenUntil: NOW, badges: [], gymLock: {}, lureUntil: 0 })
const mk = (uid, extra) => ({ uid, species: 25, nickname: "", level: 10, xp: 0, shiny: false, nature: "Hardy",
  joined: "2026-12-05", waiting: false, ...extra })

test("a v3 save loads as v4, migrated; members keep no battle fields they didn't have", () => {
  const r = read(base([mk(1)]))
  assert.equal(r.status, "ok")
  assert.equal(r.migrated, true)
  const m = plain(r.state).team[0]
  assert.equal(r.state.version, 4)
  for (const k of ["moves", "learnedTo", "hp", "status", "statusAt", "hpAt", "fainted"]) assert.equal(m[k], undefined, k)
})

test("good battle fields survive a round trip, bad ones are dropped", () => {
  const good = mk(1, { moves: [{ id: 84, pp: 0.5 }, { id: 45, pp: 1 }], learnedTo: 10, hp: 0.25, status: "par",
                       statusAt: NOW - 5, hpAt: NOW - 1, fainted: true })
  const bad = mk(2, { moves: [{ id: 84, pp: 2 }], learnedTo: 10, hp: 1.5, status: "zzz", statusAt: "x", hpAt: -1,
                      fainted: "yes" })
  const five = mk(3, { moves: [1, 2, 3, 4, 5].map(id => ({ id, pp: 1 })), learnedTo: 10 })
  const s = plain(read({ ...base([good, bad, five]), version: 4 }).state)
  const g = s.team[0]
  assert.deepEqual([g.moves, g.learnedTo, g.hp, g.status, g.statusAt, g.hpAt, g.fainted],
                   [good.moves, 10, 0.25, "par", NOW - 5, NOW - 1, true])
  for (const k of ["moves", "learnedTo", "hp", "status", "statusAt", "hpAt", "fainted"]) assert.equal(s.team[1][k], undefined, k)
  assert.equal(s.team[2].moves, undefined)                         // more than four: the moves go, learnedTo too
  assert.equal(s.team[2].learnedTo, undefined)
  const r = P.fromText(JSON.stringify(s), "2026-12-06", NOW, 5)
  assert.equal(r.migrated, false)
  assert.deepEqual(plain(r.state), s)
})

test("settle teaches moves on level-up, then evolution moves", () => {
  const s = plain(P.newGame("2026-12-06", 0, 129, { shiny: false, nature: "Hardy" }, DEX, NOW, 9).state)
  const m = s.team[0]
  const ev = []
  P.settle(s, m, DEX, ev)
  assert.deepEqual(plain(m.moves).map(x => x.id), [150])                 // a level 5 Magikarp knows Splash
  m.level = 20
  P.settle(s, m, DEX, ev)
  assert.equal(m.species, 130)
  assert.deepEqual(plain(m.moves).map(x => x.id), [150, 33, 44])
  assert.deepEqual(plain(ev).map(e => [e.type, e.move || e.to]), [["learned", 33], ["evolved", 130], ["learned", 44]])
})

test("Party.evolve (a stone) learns the new form's evolution moves", () => {
  const s = plain(P.newGame("2026-12-06", 0, 25, { shiny: false, nature: "Hardy" }, DEX, NOW, 9).state)
  P.settle(s, s.team[0], DEX, [])
  s.bag = { "thunder-stone": 1 }
  const r = plain(P.evolve(s, 1, 26, DEX))
  assert.deepEqual(r.state.team[0].moves.map(x => x.id), [45, 84, 98, 85])
  assert.deepEqual(r.events.map(e => e.type), ["evolved", "learned"])
})

test("tactics are read with the save: good fields kept, junk dropped, none when the save has none", () => {
  const raw = { ...base([mk(1), mk(2)]), version: 4,
    tactics: { order: [2, 1], bench: [2], per: { 1: { style: "support", ban: [84] } }, switchBelow: 25, junk: 1 } }
  assert.deepEqual(plain(read(raw).state.tactics),
    { order: [2, 1], bench: [2], per: { 1: { style: "support", ban: [84] } }, switchBelow: 25, switchMatchup: false })
  assert.equal(read(base([mk(1)])).state.tactics, undefined)
})
