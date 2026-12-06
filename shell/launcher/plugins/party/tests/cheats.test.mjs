// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import { load, plain } from "../../../tests/load.mjs"

const P = load(new URL("../party.js", import.meta.url).pathname)
const I = load(new URL("../idle.js", import.meta.url).pathname)
const C = load(new URL("../cheats.js", import.meta.url).pathname)
const DEX = JSON.parse(fs.readFileSync(new URL("./fixtures/dex.json", import.meta.url), "utf8"))
const NOW = Date.UTC(2026, 11, 6, 12)
const HARDY = { shiny: false, nature: "Hardy" }
const game = () => plain(P.newGame("2026-12-05", 0, 1, HARDY, DEX, NOW, 7).state)
const ctx = { dex: DEX, nowMs: NOW, today: "2026-12-06", tz: 0 }

test("every cheat refuses in the real save", () => {
  const s = game()
  for (const [name, a, b] of [["money", 5], ["item", "candy", 1], ["skip", 60], ["give", 25, false], ["level", 1, 30], ["hatch"], ["heal"], ["teach", 1, 85]])
    assert.equal(C.run(name, s, "real", a, b, ctx).error, "Cheats only work in the test save", name)
})

test("money and items add only what they say", () => {
  const s = game()
  const r = plain(C.run("money", s, "test", 5000, 0, ctx).state)
  assert.equal(r.wallet, s.wallet + 5000)
  assert.deepEqual({ ...r, wallet: s.wallet }, s)
  const i = plain(C.run("item", s, "test", "candy", 3, ctx).state)
  assert.equal(i.bag.candy, 3)
  assert.equal(C.run("item", s, "test", "egg", 1, ctx).error, "No such item")
  assert.equal(C.run("item", s, "test", "nope", 1, ctx).error, "No such item")
  assert.equal(s.wallet, 1000)                       // input untouched
})

test("skip plays like an absence of that length", () => {
  const s = game()
  const r = C.run("skip", s, "test", 120, 0, ctx)
  const back = { ...s, lastTick: s.lastTick - 120 * 60000 }
  const want = I.advance(back, NOW, DEX, 0)
  assert.deepEqual(plain(r.state), plain(want.state))
  assert.equal(C.run("skip", s, "test", 2000, 0, ctx).error !== undefined, true)
})

test("give adds any species, evolved ones too", () => {
  const s = game()
  const r = C.run("give", s, "test", 3, true, ctx)
  const m = plain(r.state).team[1]
  assert.equal(m.species, 3)
  assert.equal(m.shiny, true)
  assert.ok(plain(r.state).caught.includes(3))
  assert.equal(r.events[0].type, "joined")
  assert.deepEqual(m.met, { how: "cheat", route: "", level: 5, date: "2026-12-06" })
  assert.equal(C.run("give", s, "test", 99999, false, ctx).error, "Unknown Pokémon")
  let t = plain(r.state)
  for (let i = 0; i < 4; i++) t = plain(C.run("give", t, "test", 25, false, ctx).state)
  const boxed = C.run("give", t, "test", 25, false, ctx)
  assert.equal(plain(boxed.state).boxes[0][0].species, 25)
  assert.deepEqual(plain(boxed.events)[0].where, "box")
  assert.equal(plain(boxed.events)[0].box, 0)
  const full = plain(boxed.state)
  full.boxes = full.boxes.map((b, k) => b.map((_, i) => ({ ...full.team[1], uid: 100 + k * 30 + i })))
  full.nextUid = 2000
  assert.equal(C.run("give", full, "test", 25, false, ctx).error, "The boxes are full")
})

test("level sets the level and evolutions settle", () => {
  const s = game()                                   // a Bulbasaur, evolves at 16 and 32
  const r = C.run("level", s, "test", 1, 40, ctx)
  const m = plain(r.state).team[0]
  assert.equal(m.level, 40)
  assert.equal(m.xp, 0)
  assert.equal(m.species, 3)
  assert.equal(C.run("level", s, "test", 1, 0, ctx).error !== undefined, true)
  assert.equal(C.run("level", s, "test", 99, 10, ctx).error, "No such Pokémon")
  let t = plain(C.run("give", s, "test", 25, false, ctx).state)
  t = plain(P.toBox(t, 2, 6).state)
  assert.equal(plain(C.run("level", t, "test", 2, 12, ctx).state).boxes[6][0].level, 12)
})

test("hatch opens every egg now", () => {
  const s = game()
  assert.equal(C.run("hatch", s, "test", 0, 0, ctx).error, "No eggs")
  s.eggs = [{ id: 1, species: 25, steps: 0, need: 9999 }]
  const r = C.run("hatch", s, "test", 0, 0, ctx)
  assert.equal(plain(r.state).eggs.length, 0)
  assert.equal(plain(r.state).team[1].species, 25)
  assert.equal(r.events[0].type, "hatched")
})

test("parse reads the bar text", () => {
  const s = game()
  assert.deepEqual(plain(C.parse("money", "", s, DEX)), { a: 10000, b: 0 })
  assert.deepEqual(plain(C.parse("money", "50,000", s, DEX)), { a: 50000, b: 0 })
  assert.deepEqual(plain(C.parse("item", "candy 5", s, DEX)), { a: "candy", b: 5 })
  assert.deepEqual(plain(C.parse("item", "fire stone 2", s, DEX)), { a: "fire-stone", b: 2 })
  assert.deepEqual(plain(C.parse("skip", "2h", s, DEX)), { a: 120, b: 0 })
  assert.deepEqual(plain(C.parse("skip", "", s, DEX)), { a: 60, b: 0 })
  assert.deepEqual(plain(C.parse("give", "pikachu shiny", s, DEX)), { a: 25, b: true })
  assert.deepEqual(plain(C.parse("level", "30", s, DEX)), { a: 1, b: 30 })
  assert.deepEqual(plain(C.parse("level", "bulbasaur 30", s, DEX)), { a: 1, b: 30 })
  assert.ok(C.parse("level", "mew 30", s, DEX).error)
  const boxed = plain(P.toBox(plain(C.run("give", s, "test", 25, false, ctx).state), 2, 4).state)
  assert.deepEqual(plain(C.parse("level", "pikachu 30", boxed, DEX)), { a: 2, b: 30 })
  assert.ok(C.parse("skip", "soon", s, DEX).error)
  assert.equal(C.LIST.map(c => c.name).join(" "), "money item skip give level hatch heal teach")
})

const MOVES = JSON.parse(fs.readFileSync(new URL("./fixtures/moves.json", import.meta.url), "utf8"))
const mctx = { ...ctx, moves: MOVES }

test("heal: the team to full HP and PP, no status", () => {
  const s = game()
  Object.assign(s.team[0], { hp: 0, fainted: true, status: "psn", statusAt: NOW - 5, hpAt: NOW - 5, moves: [{ id: 33, pp: 0 }] })
  const m = plain(C.run("heal", s, "test", 0, 0, mctx).state).team[0]
  assert.deepEqual([m.hp, m.fainted, m.status, m.statusAt, m.hpAt], [undefined, undefined, undefined, undefined, NOW])
  assert.deepEqual(m.moves, [{ id: 33, pp: 1 }])
  assert.deepEqual(plain(C.parse("heal", "", s, DEX, MOVES)), { a: 0, b: 0 })
})

test("teach: a free slot, else the 4th; names and moves of several words", () => {
  const s = game()
  s.team[0].moves = [{ id: 33, pp: 1 }, { id: 45, pp: 0.5 }]
  const p = plain(C.parse("teach", "bulbasaur ice beam", s, DEX, MOVES))
  assert.deepEqual(p, { a: 1, b: 58 })
  assert.deepEqual(plain(C.parse("teach", "Bulbasaur Ice-Beam", s, DEX, MOVES)), p)
  assert.equal(C.parse("teach", "bulbasaur", s, DEX, MOVES).error, "Name and move: e.g. pikachu thunderbolt")
  assert.equal(C.parse("teach", "bulbasaur hyper beam", s, DEX, MOVES).error, "Name and move: e.g. pikachu thunderbolt")
  let r = C.run("teach", s, "test", 1, 58, mctx)
  assert.deepEqual(plain(r.state).team[0].moves, [{ id: 33, pp: 1 }, { id: 45, pp: 0.5 }, { id: 58, pp: 1 }])
  assert.deepEqual(plain(r.events), [{ type: "learned", uid: 1, species: 1, move: 58, forgot: 0 }])
  const full = plain(r.state)
  full.team[0].moves.push({ id: 22, pp: 1 })
  r = C.run("teach", full, "test", 1, 85, mctx)
  assert.deepEqual(plain(r.state).team[0].moves.map(x => x.id), [33, 45, 58, 85])
  assert.equal(plain(r.events)[0].forgot, 22)
  assert.equal(C.run("teach", full, "test", 1, 33, mctx).error, "It knows Tackle already")
  assert.equal(C.run("teach", full, "test", 1, 9999, mctx).error, "No such move")
  assert.equal(C.run("teach", full, "test", 99, 85, mctx).error, "No such Pokémon")
})

test("skip passes the moves data on and returns the battles", () => {
  const r = C.run("skip", game(), "test", 60, 0, mctx)
  assert.ok(Array.isArray(plain(r.fights)))
})
