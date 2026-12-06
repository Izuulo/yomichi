// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import { load, plain } from "../../../tests/load.mjs"

const S = load(new URL("../stats.js", import.meta.url).pathname)
const D = load(new URL("../dice.js", import.meta.url).pathname)
const I = load(new URL("../idle.js", import.meta.url).pathname)

test("dice.rng is the idle loop's rng", () => {
  const a = D.rng(1234, 56), b = I.rng(1234, 56)
  for (let i = 0; i < 5; i++) assert.equal(a(), b())
})

test("25 natures in roll order, 5 neutral, the rest +10% / -10% on two different stats", () => {
  const names = Object.keys(S.NATURES)
  assert.equal(names.length, 25)
  assert.deepEqual(names.slice(0, 6), ["Hardy", "Docile", "Serious", "Bashful", "Quirky", "Timid"])
  assert.equal(names[24], "Sassy")
  assert.deepEqual(plain(S.natureEffect("Adamant")), { up: "atk", down: "spa" })
  assert.deepEqual(plain(S.natureEffect("Timid")), { up: "spe", down: "atk" })
  assert.deepEqual(plain(S.natureEffect("Hardy")), { up: "", down: "" })
  assert.deepEqual(plain(S.natureEffect("nonsense")), { up: "", down: "" })
  let neutral = 0
  for (const n of names) { const e = S.NATURES[n]; if (!e.up) neutral++; else assert.notEqual(e.up, e.down) }
  assert.equal(neutral, 5)
})

test("the games' formula: Garchomp Lv 78 Adamant", () => {
  const base = { hp: 108, atk: 130, def: 95, spa: 80, spd: 85, spe: 102 }
  const iv = { hp: 24, atk: 12, def: 30, spa: 16, spd: 23, spe: 5 }
  const ev = { hp: 74, atk: 190, def: 91, spa: 48, spd: 84, spe: 23 }
  const want = { hp: 289, atk: 278, def: 193, spa: 135, spd: 171, spe: 171 }
  for (const k of S.KEYS) assert.equal(S.stat(k, base[k], iv[k], ev[k], 78, "Adamant"), want[k], k)
})

test("all() reads the dex's base stats; null without them", () => {
  const dex = { 445: { stats: [108, 130, 95, 80, 85, 102] }, 1: { name: "Bulbasaur" } }
  const m = { species: 445, level: 78, nature: "Adamant",
              ivs: { hp: 24, atk: 12, def: 30, spa: 16, spd: 23, spe: 5 },
              evs: { hp: 74, atk: 190, def: 91, spa: 48, spd: 84, spe: 23 } }
  assert.deepEqual(plain(S.all(m, dex)), { hp: 289, atk: 278, def: 193, spa: 135, spd: 171, spe: 171 })
  assert.equal(S.all(Object.assign({}, m, { species: 1 }), dex), null)
})

test("ivs: 0-31, the same for the same seed and uid, different across uids", () => {
  const a = plain(S.ivs(42, 7)), b = plain(S.ivs(42, 7)), c = plain(S.ivs(42, 8))
  assert.deepEqual(a, b)
  assert.notDeepEqual(a, c)
  for (const k of S.KEYS) assert.ok(Number.isInteger(a[k]) && a[k] >= 0 && a[k] <= 31)
})

test("addEvs caps 252 per stat and 510 in total", () => {
  let e = S.zeroEvs()
  e = S.addEvs(e, { atk: 3 })
  assert.equal(e.atk, 3)
  for (let i = 0; i < 200; i++) e = S.addEvs(e, { atk: 2, spe: 1 })
  assert.equal(e.atk, 252)
  assert.equal(e.spe, 200)
  for (let i = 0; i < 200; i++) e = S.addEvs(e, { hp: 3 })
  assert.equal(S.evTotal(e), 510)
  assert.equal(e.hp, 58)
  const before = plain(e)
  S.addEvs(e, { def: 1 })
  assert.deepEqual(plain(e), before, "input untouched")
})
