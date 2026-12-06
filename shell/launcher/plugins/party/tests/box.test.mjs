import { test } from "node:test"
import assert from "node:assert/strict"
import { load, plain } from "../../../tests/load.mjs"

const B = load(new URL("../box.js", import.meta.url).pathname)
const mk = uid => ({ uid, species: uid, level: 5 })
function st(team, boxed) {   // boxed: [[box, slot, uid], ...]
  const s = { team: team.map(mk), boxes: plain(B.emptyBoxes()) }
  for (const [b, i, u] of boxed || []) s.boxes[b][i] = mk(u)
  return s
}
const uids = s => plain(s.team).map(m => m.uid)

test("32 boxes of 30", () => {
  const e = plain(B.emptyBoxes())
  assert.equal(e.length, 32)
  assert.ok(e.every(b => b.length === 30 && b.every(x => x === null)))
})

test("fromList fills in order", () => {
  const b = plain(B.fromList([1, 2, 3].map(mk).concat(Array.from({ length: 30 }, (_, i) => mk(10 + i)))))
  assert.deepEqual(b[0].slice(0, 3).map(m => m.uid), [1, 2, 3])
  assert.equal(b[1][2].uid, 39)
  assert.equal(b[1][3], null)
})

test("firstFree skips taken slots and wraps", () => {
  const s = st([1], [[0, 0, 2], [0, 1, 3]])
  assert.deepEqual(plain(B.firstFree(s)), { box: 0, slot: 2 })
  assert.deepEqual(plain(B.firstFree(s, 5)), { box: 5, slot: 0 })
  for (let b = 0; b < 32; b++) for (let i = 0; i < 30; i++) s.boxes[b][i] = s.boxes[b][i] || mk(1000 + b * 30 + i)
  assert.equal(B.firstFree(s), null)
  s.boxes[1][7] = null
  assert.deepEqual(plain(B.firstFree(s, 3)), { box: 1, slot: 7 })
})

test("find, members, count", () => {
  const s = st([1, 2], [[2, 4, 9], [0, 3, 8]])
  assert.deepEqual(plain(B.find(s, 2)), { where: "team", index: 1 })
  assert.deepEqual(plain(B.find(s, 9)), { where: "box", box: 2, slot: 4 })
  assert.equal(B.find(s, 77), null)
  assert.deepEqual(plain(B.members(s)).map(m => m.uid), [8, 9])
  assert.equal(B.count(s), 2)
})

test("box to box: move, or swap when taken", () => {
  const s = st([1], [[0, 0, 5], [0, 1, 6]])
  let r = B.move(s, 5, { where: "box", box: 3, slot: 29 }, 6)
  assert.equal(r.state.boxes[3][29].uid, 5)
  assert.equal(r.state.boxes[0][0], null)
  assert.equal(s.boxes[0][0].uid, 5, "input untouched")
  r = B.move(s, 5, { where: "box", box: 0, slot: 1 }, 6)
  assert.equal(r.state.boxes[0][1].uid, 5)
  assert.equal(r.state.boxes[0][0].uid, 6)
})

test("team to box: leaves the team (no gap), swaps when taken, keeps one", () => {
  const s = st([1, 2, 3], [[0, 0, 5]])
  let r = B.move(s, 2, { where: "box", box: 1, slot: 0 }, 6)
  assert.deepEqual(uids(r.state), [1, 3])
  assert.equal(r.state.boxes[1][0].uid, 2)
  r = B.move(s, 2, { where: "box", box: 0, slot: 0 }, 6)
  assert.deepEqual(uids(r.state), [1, 5, 3])
  assert.equal(r.state.boxes[0][0].uid, 2)
  assert.equal(B.move(st([1]), 1, { where: "box", box: 0, slot: 0 }, 6).error, "The team needs one Pokémon")
})

test("box to team: swap on a member, append past the end, refused when full", () => {
  const s = st([1, 2], [[0, 0, 5]])
  let r = B.move(s, 5, { where: "team", index: 0 }, 6)
  assert.deepEqual(uids(r.state), [5, 2])
  assert.equal(r.state.boxes[0][0].uid, 1)
  r = B.move(s, 5, { where: "team", index: 4 }, 6)
  assert.deepEqual(uids(r.state), [1, 2, 5])
  assert.equal(r.state.boxes[0][0], null)
  const full = st([1, 2, 3, 4, 6, 7], [[0, 0, 5]])
  assert.equal(B.move(full, 5, { where: "team", index: 6 }, 6).error, "The team is full")
  assert.deepEqual(uids(B.move(full, 5, { where: "team", index: 2 }, 6).state), [1, 2, 5, 4, 6, 7])
})

test("team to team reorders; errors", () => {
  const s = st([1, 2, 3])
  assert.deepEqual(uids(B.move(s, 1, { where: "team", index: 2 }, 6).state), [2, 3, 1])
  assert.deepEqual(uids(B.move(s, 3, { where: "team", index: 0 }, 6).state), [3, 1, 2])
  assert.deepEqual(uids(B.move(s, 2, { where: "team", index: 9 }, 6).state), [1, 3, 2])
  assert.equal(B.move(s, 99, { where: "team", index: 0 }, 6).error, "No such Pokémon")
  assert.equal(B.move(s, 1, { where: "box", box: 32, slot: 0 }, 6).error, "No such slot")
  assert.equal(B.move(s, 1, { where: "box", box: 0, slot: 30 }, 6).error, "No such slot")
  assert.equal(B.move(s, 1, { where: "nowhere" }, 6).error, "No such slot")
})

test("read normalizes untrusted boxes and drops repeated uids", () => {
  const ok = m => m && Number.isInteger(m.uid)
  const seen = { 1: true }
  const b = plain(B.read([[mk(2), "junk", mk(1), mk(2)], "x"], ok, m => ({ uid: m.uid }), seen))
  assert.equal(b.length, 32)
  assert.ok(b.every(x => x.length === 30))
  assert.deepEqual(b[0].slice(0, 4), [{ uid: 2 }, null, null, null])
  assert.deepEqual(plain(B.read(null, ok, m => m, {})), plain(B.emptyBoxes()))
})

test("wallpapers: default by box, set one", () => {
  const s = st([1])
  assert.equal(B.wall(s, 0), 0)
  assert.equal(B.wall(s, 17), 1)
  const r = B.setWall(s, 17, 9)
  assert.equal(B.wall(r.state, 17), 9)
  assert.equal(r.state.boxWalls.length, 32)
  assert.equal(B.wall(r.state, 2), 2)
  assert.equal(B.setWall(s, 0, 16).error, "No such wallpaper")
})
