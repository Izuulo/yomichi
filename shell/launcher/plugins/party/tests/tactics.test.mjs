// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import { load, plain } from "../../../tests/load.mjs"

const T = load(new URL("../tactics.js", import.meta.url).pathname)
const DEX = JSON.parse(fs.readFileSync(new URL("./fixtures/battle-dex.json", import.meta.url), "utf8"))
const MOVES = JSON.parse(fs.readFileSync(new URL("./fixtures/moves.json", import.meta.url), "utf8"))
const mem = (uid, species, level, ids, extra = {}) => Object.assign(
  { uid, species, level, nature: "Hardy", shiny: false, moves: ids.map(id => ({ id, pp: 1 })) }, extra)
// Pikachu (1), Growlithe (2), Machop (3)
const team = () => [mem(1, 25, 20, [45, 84, 98, 86]), mem(2, 58, 20, [44, 52]), mem(3, 66, 20, [2])]
const st = (tactics) => ({ team: team(), tactics })
const ok = r => { assert.equal(r.error, undefined, r.error); return plain(r.state) }

test("read: junk gets the defaults, good fields stay", () => {
  const d = { order: [], bench: [], per: {}, switchBelow: 0, switchMatchup: false }
  assert.deepEqual(plain(T.read(undefined)), d)
  assert.deepEqual(plain(T.read([1, 2])), d)
  assert.deepEqual(plain(T.read({ order: [3, "x", 3, -1, 1], bench: "no", switchBelow: 30, switchMatchup: 1,
    per: { 1: { style: "aggressive", ban: [98, 98, "x"] }, 2: { style: "balanced" }, x: { style: "support" }, 3: null } })),
    { order: [3, 1], bench: [], per: { 1: { style: "aggressive", ban: [98] } }, switchBelow: 0, switchMatchup: false })
  assert.deepEqual(plain(T.read({ switchBelow: 50, switchMatchup: true })).switchBelow, 50)
})

test("normalize and lineup: the team order by default, left members dropped, new ones last", () => {
  assert.deepEqual(plain(T.lineup(st(undefined))), [1, 2, 3])
  assert.deepEqual(plain(T.lineup(st({ order: [3, 9, 1] }))), [3, 1, 2])          // 9 left the team, 2 is new
  assert.deepEqual(plain(T.lineup(st({ order: [3, 1, 2], bench: [1] }))), [3, 2])
  assert.deepEqual(plain(T.lineup(st({ order: [2, 1, 3], bench: [1, 2, 3] }))), [2])  // nobody fighting: the first does
  assert.deepEqual(plain(T.lineup({ team: [] })), [])
})

test("normalize: bans of forgotten moves go, the last known move is never banned", () => {
  const t = plain(T.normalize(st({ per: { 1: { ban: [98, 150] }, 3: { ban: [2] }, 9: { style: "support" } } })))
  assert.deepEqual(t.per, { 1: { ban: [98] } })                                   // 150 not known; Machop's only move
  assert.equal(T.styleOf(st({ per: { 2: { style: "support" } } }), 2), "support")
  assert.equal(T.styleOf(st(undefined), 2), "balanced")
  assert.deepEqual(plain(T.bansOf(st({ per: { 1: { ban: [98] } } }), 1)), [98])
})

test("setOrder moves a member; toggleBench keeps one fighting", () => {
  const s = st(undefined)
  assert.deepEqual(ok(T.setOrder(s, 3, 0)).tactics.order, [3, 1, 2])
  assert.deepEqual(ok(T.setOrder(s, 1, 9)).tactics.order, [2, 3, 1])
  assert.equal(T.setOrder(s, 9, 0).error, "Not on the team")
  let b = ok(T.toggleBench(s, 1))
  assert.deepEqual(plain(T.lineup(b)), [2, 3])
  b = ok(T.toggleBench(b, 2))
  assert.equal(T.toggleBench(b, 3).error, "One Pokémon has to fight")
  assert.deepEqual(plain(T.lineup(ok(T.toggleBench(b, 1)))), [1, 3])
  assert.equal(s.tactics, undefined)                                               // input untouched
})

test("setStyle, nextStyle, toggleBan, setSwitch", () => {
  const s = st(undefined)
  const a = ok(T.setStyle(s, 2, "aggressive"))
  assert.deepEqual(a.tactics.per, { 2: { style: "aggressive" } })
  assert.deepEqual(ok(T.setStyle(a, 2, "balanced")).tactics.per, {})
  assert.equal(T.setStyle(s, 2, "wild").error, "No such style")
  assert.deepEqual(["aggressive", "balanced", "support"].map(T.nextStyle), ["balanced", "support", "aggressive"])
  let b = ok(T.toggleBan(s, 2, 44))
  assert.deepEqual(b.tactics.per, { 2: { ban: [44] } })
  assert.equal(T.toggleBan(b, 2, 52).error, "One move has to stay allowed")
  assert.equal(T.toggleBan(s, 3, 2).error, "One move has to stay allowed")
  assert.equal(T.toggleBan(s, 2, 85).error, "Not a move it knows")
  assert.deepEqual(ok(T.toggleBan(b, 2, 44)).tactics.per, {})
  const w = ok(T.setSwitch(s, 25, true)).tactics
  assert.equal(w.switchBelow, 25)
  assert.equal(w.switchMatchup, true)
  assert.equal(T.setSwitch(s, 30, false).error, "Switch below: 0, 25 or 50")
})

test("side: the lineup that can fight, with style and bans, and the team switches", () => {
  const s = st({ order: [2, 1, 3], bench: [3], per: { 1: { style: "support", ban: [98] } }, switchBelow: 50 })
  s.team[1].fainted = true
  s.team[1].hp = 0.3
  const side = T.side(s, DEX, MOVES)
  assert.equal(side.kind, "you")
  assert.deepEqual(plain(side.fighters.map(f => f.uid)), [1])                     // Growlithe fainted, Machop benched
  assert.equal(side.fighters[0].style, "support")
  assert.deepEqual(plain(side.fighters[0].ban), [98])
  assert.equal(side.switchBelow, 50)
  assert.equal(side.switchMatchup, false)
  assert.equal(T.canFight({ hp: 0 }), false)
  assert.equal(T.canFight({}), true)
  assert.equal(T.canFight({ hp: 0.6 }), true)
})
