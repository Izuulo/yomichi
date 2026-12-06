// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import { load, plain } from "../../../tests/load.mjs"

const P = load(new URL("../party.js", import.meta.url).pathname)
const St = load(new URL("../stats.js", import.meta.url).pathname)
const NOW = Date.UTC(2026, 11, 6, 12, 0, 0)

const mk = uid => ({ uid, species: 25, nickname: "", level: 5, xp: 0, shiny: false, nature: "Jolly",
                     joined: "2026-12-05", waiting: false })
const V2 = { version: 2, start: "2026-12-05", baseline: 0, xpHanded: 0, contributions: 0, expShare: false, nextUid: 2,
  lastSync: "", lastError: "", team: [mk(1)], box: Array.from({ length: 35 }, (_, i) => mk(10 + i)),
  wallet: 500, bag: { poke: 1 }, seen: [25], caught: [25], route: "meadow", catchRule: "new", lastTick: NOW,
  seed: 77, recent: {}, moneyHanded: 0, eggs: [], nextEgg: 1, journal: [], seenUntil: NOW, badges: [], gymLock: {},
  lureUntil: 0 }
const read = (raw, seed) => P.fromText(JSON.stringify(raw), "2026-12-06", NOW, seed === undefined ? 5 : seed)

test("a v2 box of 35 fills box 0, then 5 of box 1, in order", () => {
  const r = read(V2)
  assert.equal(r.status, "ok")
  assert.equal(r.migrated, true)
  const s = plain(r.state)
  assert.equal(s.version, 4)
  assert.equal(s.box, undefined)
  assert.deepEqual(s.boxes[0].map(m => m.uid), Array.from({ length: 30 }, (_, i) => 10 + i))
  assert.deepEqual(s.boxes[1].slice(0, 5).map(m => m.uid), [40, 41, 42, 43, 44])
  assert.equal(s.boxes[1][5], null)
  assert.equal(s.nextUid, 45)
  assert.equal(s.boxWalls, undefined)
})

test("IVs are filled from the save's seed and stay the same across loads", () => {
  const a = plain(read(V2, 5).state), b = plain(read(V2, 6).state)
  assert.deepEqual(a.boxes[1][4].ivs, plain(St.ivs(77, 44)))
  assert.deepEqual(a.team[0].ivs, plain(St.ivs(77, 1)))
  assert.deepEqual(a, b)
  assert.deepEqual(a.team[0].evs, { hp: 0, atk: 0, def: 0, spa: 0, spd: 0, spe: 0 })
})

test("a v3 save round-trips", () => {
  const s = plain(read(V2).state)
  s.boxes[3][29] = s.boxes[0][0]; s.boxes[0][0] = null
  s.boxes[3][29].met = { how: "caught", route: "woods", level: 4, date: "2026-12-06" }
  s.team[0].evs = { hp: 4, atk: 252, def: 0, spa: 0, spd: 0, spe: 254 - 4 }
  s.boxWalls = Array.from({ length: 32 }, (_, i) => (i * 3) % 16)
  const r = P.fromText(JSON.stringify(s), "2026-12-06", NOW + 999, 9)
  assert.equal(r.status, "ok")
  assert.equal(r.migrated, false)
  assert.deepEqual(plain(r.state), s)
})

test("a v5 save is newer", () => {
  assert.equal(read({ ...V2, version: 5 }).status, "newer")
})

test("malformed boxes are normalized: lengths, junk, repeated uids", () => {
  const s = plain(read(V2).state)
  const raw = { ...s, boxes: [[mk(1), "junk", mk(50), mk(50), null, { uid: "x" }], "nope", [mk(51)]] }
  const r = plain(read(raw).state)
  assert.equal(r.boxes.length, 32)
  assert.ok(r.boxes.every(b => b.length === 30))
  assert.equal(r.boxes[0][0], null)          // uid 1 is in the team
  assert.equal(r.boxes[0][1], null)
  assert.equal(r.boxes[0][2].uid, 50)
  assert.equal(r.boxes[0][3], null)
  assert.equal(r.boxes[2][0].uid, 51)
  assert.equal(r.nextUid, 52 > s.nextUid ? 52 : s.nextUid)
  assert.equal(plain(read({ ...s, boxes: "x" }).state).boxes.length, 32)
})

test("boxWalls: kept when 32 wallpapers, else left out", () => {
  const s = plain(read(V2).state)
  const ok = Array.from({ length: 32 }, () => 15)
  assert.deepEqual(plain(read({ ...s, boxWalls: ok }).state).boxWalls, ok)
  for (const bad of [[1, 2], ok.map((x, i) => i ? x : 16), "x", ok.map((x, i) => i ? x : 1.5)])
    assert.equal(plain(read({ ...s, boxWalls: bad }).state).boxWalls, undefined)
})

test("met junk is dropped, good met kept", () => {
  const s = plain(read(V2).state)
  s.team[0].met = { how: "starter", route: "", level: 5, date: "2026-12-05" }
  s.boxes[0][0].met = { how: "stolen", route: "", level: 5, date: "x" }
  s.boxes[0][1].met = 7
  const r = plain(read(s).state)
  assert.deepEqual(r.team[0].met, s.team[0].met)
  assert.equal(r.boxes[0][0].met, undefined)
  assert.equal(r.boxes[0][1].met, undefined)
})
