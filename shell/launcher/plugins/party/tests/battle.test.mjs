// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import { load, plain } from "../../../tests/load.mjs"

const B = load(new URL("../battle.js", import.meta.url).pathname)
const D = load(new URL("../dice.js", import.meta.url).pathname)
const DEX = JSON.parse(fs.readFileSync(new URL("./fixtures/battle-dex.json", import.meta.url), "utf8"))
const MOVES = JSON.parse(fs.readFileSync(new URL("./fixtures/moves.json", import.meta.url), "utf8"))
const half = () => 0.5                       // fixed dice: no crits, every move with acc ≥ 50 hits, no coin flips
const mem = (species, level, ids, extra = {}) => Object.assign(
  { uid: species, species, level, nature: "Hardy", shiny: false, moves: ids.map(id => ({ id, pp: 1 })) }, extra)
const fi = (species, level, ids, extra = {}, opts = {}) => B.fighter(mem(species, level, ids, extra), DEX, MOVES, opts)
const you = (...fighters) => ({ kind: "you", fighters, switchBelow: 0, switchMatchup: false })
const wild = (...fighters) => ({ kind: "wild", fighters })
const ctx = { dex: DEX, moves: MOVES }
const texts = r => r.turns.map(e => e.text)

test("damage: the formula, its floors and its edges", () => {
  // Lv 50, power 90, A = D, STAB, ×4 (Thunderbolt on Gyarados): 41 base → 34 at the lowest roll, 41 at the highest
  const o = { level: 50, power: 90, atk: 100, def: 100, stab: true, eff: 4, crit: false, burned: false }
  assert.equal(B.damage({ ...o, roll: 0 }), 204)
  assert.equal(B.damage({ ...o, roll: 0.999 }), 244)
  assert.equal(B.damage({ ...o, roll: 0.999, crit: true }), 364)          // 41 → 61 → 91 → 364
  assert.equal(B.damage({ ...o, roll: 0.999, burned: true }), 122)
  assert.equal(B.damage({ ...o, eff: 0, roll: 0.5 }), 0)
  assert.equal(B.damage({ level: 1, power: 10, atk: 1, def: 999, stab: false, eff: 0.25, crit: false, burned: true, roll: 0 }), 1)
})

test("stages: ×(2+s)/2 up, 2/(2−s) down; accuracy by thirds", () => {
  assert.equal(B.stageMult(0), 1)
  assert.equal(B.stageMult(2), 2)
  assert.equal(B.stageMult(6), 4)
  assert.equal(B.stageMult(-2), 0.5)
  assert.equal(B.accMult(-1), 0.75)
  assert.equal(B.accMult(3), 2)
})

test("hitCount: 2–5 as 35/35/15/15, fixed counts as given, one otherwise", () => {
  const m = { minHits: 2, maxHits: 5 }
  assert.deepEqual([0.1, 0.5, 0.8, 0.9].map(x => B.hitCount(m, () => x)), [2, 3, 4, 5])
  assert.equal(B.hitCount({ minHits: 2, maxHits: 2 }, half), 2)
  assert.equal(B.hitCount({}, half), 1)
})

test("usable: what B1 never picks", () => {
  assert.equal(B.usable(MOVES[85]), true)
  assert.equal(B.usable(MOVES[14]), true)        // stat move
  assert.equal(B.usable(MOVES[105]), true)       // healing
  assert.equal(B.usable(MOVES[79]), true)        // ailment
  assert.equal(B.usable(MOVES[12]), false)       // OHKO: skipped
  assert.equal(B.usable(MOVES[150]), false)      // Splash: no known effect
})

test("fighter: HP and PP from their shares, the fallback move without data", () => {
  const f = fi(25, 10, [85, 98], { hp: 0.5, moves: [{ id: 85, pp: 0.5 }, { id: 98, pp: 1 }] })
  assert.equal(f.maxHp, 27)                      // Pikachu Lv 10, IVs 0: floor(70 × 10 / 100) + 10 + 10
  assert.equal(f.hp, 14)                         // ceil(27 × 0.5)
  assert.deepEqual(plain(f.moves), [{ id: 85, pp: 7, max: 15 }, { id: 98, pp: 30, max: 30 }])
  assert.equal(fi(25, 10, [85], { hp: 0 }).hp, 0)
  const none = fi(92, 10, [])
  assert.deepEqual(plain(none.moves), [{ id: -1, pp: 99, max: 99 }])
  assert.equal(none.name, "Gastly")
  assert.equal(B.foe(DEX, MOVES, 133, 10, 10).moves.length, 4)
})

test("canGive: one major status, type immunities", () => {
  assert.equal(B.canGive(fi(58, 10, [33]), "brn"), false)        // Fire can't burn
  assert.equal(B.canGive(fi(25, 10, [33]), "par"), false)        // Electric can't be paralysed
  assert.equal(B.canGive(fi(92, 10, [33]), "tox"), false)        // Poison can't be poisoned
  assert.equal(B.canGive(fi(133, 10, [33]), "par"), true)
  assert.equal(B.canGive(fi(133, 10, [33], { status: "slp" }), "par"), false)
  assert.equal(B.canGive(fi(133, 10, [33], { status: "slp" }), "conf"), true)
})

test("choose: the best damage, bans, Struggle", () => {
  const gyara = fi(130, 20, [33])
  assert.equal(B.choose(fi(25, 20, [98, 85]), gyara, ctx, half), 1)                     // Thunderbolt
  assert.equal(B.choose(fi(25, 20, [98, 85], {}, { ban: [85] }), gyara, ctx, half), 0)   // banned: Quick Attack
  assert.equal(B.choose(fi(25, 20, [85], {}, { ban: [85] }), gyara, ctx, half), 0)       // only a banned one: used
  assert.equal(B.choose(fi(25, 20, [85], { moves: [{ id: 85, pp: 0 }] }), gyara, ctx, half), -1)
  assert.equal(B.choose(fi(129, 5, [150]), gyara, ctx, half), -1)                        // Splash only: Struggle
  assert.equal(B.choose(fi(1, 10, [12, 33]), gyara, ctx, half), 1)                       // Guillotine never
})

test("run: the same dice give the same fight", () => {
  const go = () => plain(B.run(you(fi(25, 12, [84, 98])), wild(B.foe(DEX, MOVES, 133, 10, 10)), D.rng(7, 3), ctx))
  const r = go()
  assert.deepEqual(go(), r)
  assert.ok(r.winner === "a" || r.winner === "b")
  assert.equal(r.turns[0].kind, "send")
  assert.ok(r.turns.some(e => e.kind === "faint"))
  for (const e of r.turns) assert.equal(e.s.length, 6)
  for (const e of r.turns.filter(e => e.kind === "faint")) {
    const side = e.side === "a" ? 1 : 4
    assert.equal(e.s[side][e.who], 0)              // a faint is logged on the side of the one that fainted
  }
})

test("order: priority first, then Speed; paralysis halves Speed", () => {
  const first = r => r.turns.find(e => e.kind === "move").side
  // Pikachu (Speed 23) outruns Machop (12)
  assert.equal(first(B.run(you(fi(66, 10, [33])), wild(fi(25, 10, [33])), half, ctx)), "b")
  // Quick Attack goes first anyway
  assert.equal(first(B.run(you(fi(66, 10, [98])), wild(fi(25, 10, [33])), half, ctx)), "a")
  // a paralysed Pikachu (11.5) is slower than Machop
  assert.equal(first(B.run(you(fi(66, 10, [33])), wild(fi(25, 10, [33], { status: "par" })), half, ctx)), "a")
})

test("immunity: no damage and the line says so", () => {
  const r = B.run(you(fi(133, 10, [33])), wild(fi(92, 10, [92])), half, ctx)
  const hit = r.turns.find(e => e.side === "a" && e.kind === "move")
  assert.equal(hit.eff, 0)
  assert.equal(hit.dmg, 0)
  assert.match(hit.text, /doesn't affect the wild Gastly/)
})

test("crits: a high crit rate move crits where Tackle doesn't", () => {
  const tenth = () => 0.1                        // 0.1 < 1/8 (stage 1) but ≥ 1/24 (stage 0)
  const chop = B.run(you(fi(66, 10, [2])), wild(fi(133, 10, [45])), tenth, { ...ctx, maxTurns: 1 })
  assert.equal(chop.turns.find(e => e.kind === "move" && e.side === "a").crit, true)
  const tackle = B.run(you(fi(66, 10, [33])), wild(fi(133, 10, [45])), tenth, { ...ctx, maxTurns: 1 })
  assert.equal(tackle.turns.find(e => e.kind === "move" && e.side === "a").crit, false)
})

test("sleep: falls asleep, sleeps its turns, wakes up", () => {
  const r = B.run(you(fi(1, 10, [79])), wild(fi(133, 10, [33])), half, ctx)
  const t = texts(r)
  const fell = t.indexOf("The wild Eevee fell asleep!")
  assert.ok(fell >= 0)
  const woke = t.indexOf("The wild Eevee woke up!")
  assert.ok(woke > fell)
  assert.equal(t.slice(fell, woke).filter(x => x === "The wild Eevee is fast asleep.").length, 2)   // 1 + floor(0.5 × 3)
})

test("multi-hit, drain and recoil", () => {
  const fury = B.run(you(fi(133, 20, [31])), wild(fi(133, 20, [45])), half, { ...ctx, maxTurns: 1 })
  assert.equal(fury.turns.find(e => e.kind === "move" && e.side === "a").hits, 3)
  const absorb = B.run(you(fi(1, 10, [71], { hp: 0.5 })), wild(fi(129, 10, [150])), half, { ...ctx, maxTurns: 1 })
  assert.ok(texts(absorb).includes("The wild Magikarp had its energy drained!"))
  const takeDown = B.run(you(fi(133, 10, [36])), wild(fi(129, 10, [150])), half, { ...ctx, maxTurns: 1 })
  assert.ok(texts(takeDown).includes("Eevee is damaged by recoil!"))
})

test("Struggle: with no PP left, typeless, with recoil", () => {
  const r = B.run(you(fi(133, 10, [33], { moves: [{ id: 33, pp: 0 }] })), wild(fi(92, 10, [92])), half, { ...ctx, maxTurns: 1 })
  const s = r.turns.find(e => e.side === "a" && e.kind === "struggle")
  assert.ok(s && s.dmg > 0)                      // hits a Ghost: Struggle has no type
  assert.ok(texts(r).includes("Eevee is damaged by recoil!"))
})

test("turn cap: the higher HP share wins, ties go to b", () => {
  const capped = { ...ctx, maxTurns: 3 }
  const tie = B.run(you(fi(133, 10, [45])), wild(fi(133, 10, [45])), half, capped)
  assert.equal(tie.winner, "b")
  assert.equal(Math.max(...tie.turns.map(e => e.t)), 3)
  assert.equal(B.run(you(fi(133, 10, [45])), wild(fi(133, 10, [45], { hp: 0.5 })), half, capped).winner, "a")
})

test("switching: below the line to the healthiest, a bad matchup to a resist, once each", () => {
  const low = you(fi(133, 10, [33], { uid: 1, hp: 0.3 }), fi(161, 10, [33], { uid: 2 }))
  low.switchBelow = 50
  const r = B.run(low, wild(fi(133, 10, [33])), half, ctx)
  const sw = r.turns.find(e => e.t === 1 && e.side === "a")
  assert.equal(sw.kind, "switch")
  assert.equal(sw.vol, true)
  const per = {}
  for (const e of r.turns) if (e.side === "a" && e.vol) per[e.who] = (per[e.who] || 0) + 1
  for (const k in per) assert.ok(per[k] <= 1)

  const bad = you(fi(130, 20, [33], { uid: 1 }), fi(1, 20, [22], { uid: 2 }))
  bad.switchMatchup = true
  const m = B.run(bad, wild(fi(25, 20, [85])), half, ctx)
  const first = m.turns.find(e => e.t === 1 && e.side === "a")
  assert.equal(first.kind, "switch")
  assert.match(first.text, /Go! Bulbasaur!/)
})

test("writeBack: HP, PP and status go back as shares", () => {
  const m = mem(25, 12, [84, 98], { uid: 5 })
  const r = B.run(you(B.fighter(m, DEX, MOVES)), wild(B.foe(DEX, MOVES, 133, 10, 10)), D.rng(1, 1), ctx)
  const f = r.a[0]
  B.writeBack(m, f, 1000)
  assert.equal(m.hp, f.hp / f.maxHp)
  assert.equal(m.hpAt, 1000)
  for (const x of m.moves) assert.ok(x.pp >= 0 && x.pp <= 1)
  assert.ok(m.moves.some(x => x.pp < 1))
  assert.equal(m.fainted === true, f.hp === 0)
  assert.equal(B.ready(DEX, MOVES), true)
  assert.equal(B.ready(DEX, {}), false)
  assert.equal(B.ready({ 1: { name: "Bulbasaur" } }, MOVES), false)
})
