// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import { load, plain } from "../../../tests/load.mjs"

const M = load(new URL("../moves.js", import.meta.url).pathname)
const DEX = JSON.parse(fs.readFileSync(new URL("./fixtures/battle-dex.json", import.meta.url), "utf8"))
const MOVES = JSON.parse(fs.readFileSync(new URL("./fixtures/moves.json", import.meta.url), "utf8"))
const ids = m => plain(m.moves.map(x => x.id))

test("learnedAt: moves at or below the level, in learn order", () => {
  assert.deepEqual(plain(M.learnedAt(DEX, 1, 1)), [33, 45])
  assert.deepEqual(plain(M.learnedAt(DEX, 1, 9)), [33, 45, 22, 71])
  assert.deepEqual(plain(M.learnedAt(DEX, 130, 20)), [44, 33, 150])    // the evolution move (level 0) first
  assert.deepEqual(plain(M.learnedAt(DEX, 4242, 50)), [])
  assert.deepEqual(plain(M.learnedAt({ 1: { name: "Bulbasaur" } }, 1, 50)), [])
})

test("initial: the last four, full PP", () => {
  assert.deepEqual(plain(M.initial(DEX, 1, 15)), [{ id: 22, pp: 1 }, { id: 71, pp: 1 }, { id: 79, pp: 1 }, { id: 92, pp: 1 }])
  assert.deepEqual(plain(M.initial(DEX, 25, 5)), [{ id: 45, pp: 1 }, { id: 84, pp: 1 }, { id: 98, pp: 1 }])
})

test("teach: a free slot, else the oldest goes; known moves are kept", () => {
  const m = { moves: [{ id: 1, pp: 1 }, { id: 2, pp: 0.5 }] }
  assert.equal(M.teach(m, 2), null)
  assert.equal(M.teach(m, 3), 0)
  assert.equal(M.teach(m, 4), 0)
  assert.equal(M.teach(m, 5), 1)
  assert.deepEqual(plain(m.moves), [{ id: 2, pp: 0.5 }, { id: 3, pp: 1 }, { id: 4, pp: 1 }, { id: 5, pp: 1 }])
  const fresh = {}
  assert.equal(M.teach(fresh, 9), 0)
  assert.deepEqual(plain(fresh.moves), [{ id: 9, pp: 1 }])
})

test("catchUp: the first time quietly gives the initial four", () => {
  const m = { uid: 1, species: 1, level: 10 }
  const ev = []
  M.catchUp(m, DEX, ev)
  assert.deepEqual(ids(m), [33, 45, 22, 71])
  assert.equal(m.learnedTo, 10)
  assert.deepEqual(ev, [])
})

test("catchUp: levelling past learn levels teaches and reports, replacing the oldest", () => {
  const m = { uid: 1, species: 1, level: 10 }
  M.catchUp(m, DEX, [])
  m.level = 15
  const ev = []
  M.catchUp(m, DEX, ev)
  assert.deepEqual(ids(m), [22, 71, 79, 92])
  assert.deepEqual(plain(ev), [{ type: "learned", uid: 1, species: 1, move: 79, forgot: 33 },
                               { type: "learned", uid: 1, species: 1, move: 92, forgot: 45 }])
  assert.equal(m.learnedTo, 15)
  M.catchUp(m, DEX, ev)
  assert.equal(ev.length, 2)                                      // nothing new at the same level
})

test("catchUp: nothing without a learnset (old data)", () => {
  const m = { uid: 1, species: 1, level: 10 }
  M.catchUp(m, { 1: { name: "Bulbasaur" } }, [])
  assert.equal(m.moves, undefined)
  assert.equal(m.learnedTo, undefined)
})

test("onEvolve: only the new form's evolution moves and moves at exactly this level", () => {
  const m = { uid: 7, species: 1, level: 16 }
  M.catchUp(m, DEX, [])
  assert.deepEqual(ids(m), [22, 71, 79, 92])
  m.species = 2
  const ev = []
  M.onEvolve(m, DEX, ev)
  assert.deepEqual(ids(m), [71, 79, 92, 105])                     // Recover at 16; Ivysaur's level-1 moves aren't taught
  assert.deepEqual(plain(ev), [{ type: "learned", uid: 7, species: 2, move: 105, forgot: 22 }])
  const k = { uid: 8, species: 129, level: 20 }
  M.catchUp(k, DEX, [])
  assert.deepEqual(ids(k), [150, 33])
  k.species = 130
  M.onEvolve(k, DEX, [])
  assert.deepEqual(ids(k), [150, 33, 44])                         // Bite, learned on evolution
})

test("info and maxPp", () => {
  assert.equal(M.info(MOVES, 85).name, "Thunderbolt")
  assert.equal(M.info(MOVES, 9999), null)
  assert.equal(M.info(null, 85), null)
  assert.equal(M.maxPp(MOVES, 85), 15)
  assert.equal(M.maxPp(MOVES, 9999), 0)
})
