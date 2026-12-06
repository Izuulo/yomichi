// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import { load, plain } from "../../../tests/load.mjs"

const W = load(new URL("../walker.js", import.meta.url).pathname)

// A 2560x1440 monitor at (0, 984) with a 34 px bar on top, showing workspace 1.
const MON = { id: 0, name: "DP-3", x: 0, y: 984, width: 2560, height: 1440, scale: 1, reserved: [0, 34, 0, 0],
              activeWorkspace: { id: 1, name: "1" }, specialWorkspace: { id: 0, name: "" } }
let n = 0
const win = (x, y, w, h, more = {}) => ({ address: "0x" + (++n), at: [x, MON.y + y], size: [w, h], workspace: { id: 1, name: "1" },
                                          floating: false, fullscreen: 0, mapped: true, hidden: false, pinned: false, focusHistoryID: 5, ...more })
const OPTS = { spriteH: 90, half: 25 }
// a constant "random" source, and one that plays a list (then repeats the last value)
const rnd = v => () => v
const seq = (...v) => { let i = 0; return () => v[Math.min(i++, v.length - 1)] }

test("platforms: the floor and the walkable window tops of the active workspace, in monitor coordinates", () => {
  const top = win(10, 44, 1260, 600)              // under the bar: the sprite would cover it
  const low = win(10, 660, 1260, 760)
  const other = win(1300, 500, 400, 400, { workspace: { id: 2, name: "2" } })
  const gone = win(1300, 500, 400, 400, { hidden: true })
  const p = W.platforms([top, low, other, gone], MON, OPTS)
  assert.equal(p.fullscreen, false)
  assert.equal(p.width, 2560)
  assert.equal(p.floor, 1440)
  assert.deepEqual(plain(p.list), [
    { id: low.address, wx: 10, x1: 10, x2: 1270, y: 660 },
    { id: "floor", wx: 0, x1: 0, x2: 2560, y: 1440 }
  ])
})

test("platforms: a floating window covers the part of a tiled edge under it; tiny pieces are dropped", () => {
  const tiled = win(0, 600, 2000, 800)
  const float = win(500, 400, 600, 400, { floating: true })
  const sliver = win(1980, 500, 400, 400, { floating: true, focusHistoryID: 9 })
  const p = W.platforms([tiled, float, sliver], MON, OPTS)
  const t = plain(p.list).filter(q => q.id === tiled.address).map(q => [q.x1, q.x2])
  assert.deepEqual(t, [[0, 500], [1100, 1980]])
  // the newer floating window (lower focusHistoryID) is on top of the older one
  const a = win(100, 300, 600, 300, { floating: true, focusHistoryID: 1 })
  const b = win(0, 200, 600, 300, { floating: true, focusHistoryID: 2 })
  const q = plain(W.platforms([a, b], MON, OPTS).list)
  assert.deepEqual(q.find(x => x.id === a.address), { id: a.address, wx: 100, x1: 100, x2: 700, y: 300 })
  assert.deepEqual(q.filter(x => x.id === b.address).map(x => [x.x1, x.x2]), [[0, 600]])
})

test("platforms: a covered edge piece shorter than 40 px is not walkable", () => {
  const tiled = win(0, 600, 1000, 800)
  const f = win(20, 500, 960, 400, { floating: true })        // leaves 20 px on each side
  assert.deepEqual(plain(W.platforms([tiled, f], MON, OPTS).list).filter(q => q.id === tiled.address), [])
})

test("platforms: the shown special workspace counts and sits on top; a fullscreen window hides the leader", () => {
  const mon = { ...MON, specialWorkspace: { id: -98, name: "special:music" } }
  const tiled = win(0, 600, 2000, 800)
  const music = win(400, 300, 1200, 800, { workspace: { id: -98, name: "special:music" } })
  const p = plain(W.platforms([tiled, music], mon, OPTS).list)
  assert.deepEqual(p.filter(q => q.id === tiled.address).map(q => [q.x1, q.x2]), [[0, 400], [1600, 2000]])
  assert.ok(p.find(q => q.id === music.address))
  assert.equal(W.platforms([win(0, 0, 2560, 1440, { fullscreen: 2 })], MON, OPTS).fullscreen, true)
  // a fullscreen window on another workspace does not count
  assert.equal(W.platforms([win(0, 0, 2560, 1440, { fullscreen: 2, workspace: { id: 3, name: "3" } })], MON, OPTS).fullscreen, false)
})

test("platforms: monitor scale and position", () => {
  const mon = { ...MON, x: 2560, y: 0, width: 3840, height: 2160, scale: 1.5, reserved: [0, 0, 0, 0] }
  const w = { ...win(0, 0, 400, 300), at: [2660, 500] }
  const p = plain(W.platforms([w], mon, OPTS))
  assert.equal(p.width, 2560); assert.equal(p.floor, 1440)
  assert.deepEqual(p.list[0], { id: w.address, wx: 100, x1: 100, x2: 500, y: 500 })
})

const world = (...pieces) => ({ fullscreen: false, width: 2560, floor: 1440, half: 25,
                                list: pieces.concat([{ id: "floor", wx: 0, x1: 0, x2: 2560, y: 1440 }]) })

test("spawn: falls from the top in the middle 80 %", () => {
  const s = plain(W.spawn(world(), rnd(0)))
  assert.equal(s.mode, "fall"); assert.equal(s.x, 256); assert.equal(s.y, 0)
  assert.equal(plain(W.spawn(world(), rnd(0.999999))).x < 2560 * 0.9 + 1, true)
})

test("step: gravity pulls a falling walker down until it lands on the first platform it crosses", () => {
  const wd = world({ id: "a", wx: 0, x1: 0, x2: 1000, y: 500 }, { id: "b", wx: 0, x1: 0, x2: 1000, y: 800 })
  let s = { x: 300, y: 0, vx: 0, vy: 0, mode: "fall", on: "", rel: 0, dir: 1, timer: 0 }
  s = W.step(s, wd, 0.1, rnd(0.5))
  assert.equal(s.mode, "fall"); assert.ok(s.y > 0 && s.vy > 0)
  for (let i = 0; i < 100 && s.mode === "fall"; i++) s = W.step(s, wd, 0.05, rnd(0.5))
  assert.equal(s.mode, "idle"); assert.equal(s.on, "a"); assert.equal(s.y, 500); assert.equal(s.vy, 0)
  assert.equal(s.rel, 300)
  assert.ok(s.timer >= 0.3 && s.timer <= 1)
})

test("step: a fall off the side lands on the floor; walls stop it", () => {
  let s = { x: 2550, y: 1000, vx: 300, vy: 0, mode: "fall", on: "", rel: 0, dir: 1, timer: 0 }
  for (let i = 0; i < 100 && s.mode === "fall"; i++) s = W.step(s, world(), 0.05, rnd(0.5))
  assert.equal(s.on, "floor"); assert.equal(s.x, 2560 - 25)
})

test("step: idle waits, then walks; walking moves along the platform at 60 px/s", () => {
  const wd = world({ id: "a", wx: 0, x1: 0, x2: 1000, y: 500 })
  let s = { x: 300, y: 500, vx: 0, vy: 0, mode: "idle", on: "a", rel: 300, dir: 1, timer: 0.05 }
  s = W.step(s, wd, 0.1, rnd(0.9))
  assert.equal(s.mode, "walk"); assert.equal(s.dir, 1)
  s = W.step(s, wd, 0.1, rnd(0.9))
  assert.equal(s.x, 306); assert.equal(s.rel, 306); assert.equal(s.y, 500)
  // a low roll stops it now and then
  assert.equal(W.step(s, wd, 0.1, rnd(0.001)).mode, "idle")
})

test("step: riding: a window that moves carries the walker; when it is gone the walker falls", () => {
  let s = { x: 300, y: 500, vx: 0, vy: 0, mode: "idle", on: "a", rel: 300, dir: 1, timer: 5 }
  s = W.step(s, world({ id: "a", wx: 100, x1: 100, x2: 1100, y: 420 }), 0.05, rnd(0.5))
  assert.equal(s.x, 400); assert.equal(s.y, 420); assert.equal(s.mode, "idle")
  s = W.step(s, world(), 0.05, rnd(0.5))
  assert.equal(s.mode, "fall"); assert.equal(s.on, "")
  // still there, but a window now covers the spot it stands on
  let t = { x: 300, y: 500, vx: 0, vy: 0, mode: "idle", on: "a", rel: 300, dir: 1, timer: 5 }
  t = W.step(t, world({ id: "a", wx: 0, x1: 0, x2: 200, y: 500 }, { id: "a", wx: 0, x1: 400, x2: 1000, y: 500 }), 0.05, rnd(0.5))
  assert.equal(t.mode, "fall")
})

test("step: at an edge it hops to a near platform ahead (60 %)", () => {
  const wd = world({ id: "a", wx: 0, x1: 0, x2: 1000, y: 500 }, { id: "b", wx: 1100, x1: 1100, x2: 1800, y: 400 })
  let s = { x: 990, y: 500, vx: 0, vy: 0, mode: "walk", on: "a", rel: 990, dir: 1, timer: 0 }
  s = W.step(s, wd, 0.1, rnd(0.3))
  assert.equal(s.mode, "fall"); assert.ok(s.vx > 0); assert.ok(s.vy < 0)
  for (let i = 0; i < 100 && s.mode === "fall"; i++) s = W.step(s, wd, 0.02, rnd(0.3))
  assert.equal(s.on, "b"); assert.equal(s.y, 400)
})

test("step: at an edge it steps off (40 %) or turns around; a platform too high is no hop target", () => {
  const wd = world({ id: "a", wx: 0, x1: 0, x2: 1000, y: 500 })
  const s = { x: 990, y: 500, vx: 0, vy: 0, mode: "walk", on: "a", rel: 990, dir: 1, timer: 0 }
  // rolls: stop?, hop?, step off?
  const off = W.step(s, wd, 0.1, seq(0.9, 0.9, 0.2))
  assert.equal(off.mode, "fall"); assert.ok(off.x > 1000); assert.equal(off.vy, 0)
  const turn = W.step(s, wd, 0.1, seq(0.9, 0.9, 0.7))
  assert.equal(turn.mode, "walk"); assert.equal(turn.dir, -1); assert.ok(turn.x <= 1000)
  const high = { ...world({ id: "a", wx: 0, x1: 0, x2: 1000, y: 500 }, { id: "b", wx: 1100, x1: 1100, x2: 1800, y: 200 }), list: [] }
  high.list = [{ id: "a", wx: 0, x1: 0, x2: 1000, y: 500 }, { id: "b", wx: 1100, x1: 1100, x2: 1800, y: 200 }]
  assert.equal(W.step(s, high, 0.1, seq(0.9, 0.1, 0.7)).dir, -1)
})

test("step: it hops down onto the floor that runs on under the edge", () => {
  const wd = world({ id: "a", wx: 1285, x1: 1285, x2: 2551, y: 742 })
  let s = { x: 1295, y: 742, vx: 0, vy: 0, mode: "walk", on: "a", rel: 10, dir: -1, timer: 0 }
  s = W.step(s, wd, 0.1, seq(0.9, 0.1))
  assert.equal(s.mode, "fall"); assert.ok(s.vx < 0); assert.ok(s.vy < 0)
  for (let i = 0; i < 200 && s.mode === "fall"; i++) s = W.step(s, wd, 0.02, rnd(0.9))
  assert.equal(s.on, "floor"); assert.equal(s.y, 1440); assert.ok(s.x < 1285)
})

test("step: the floor's ends turn it around, never off the screen", () => {
  const s = { x: 2530, y: 1440, vx: 0, vy: 0, mode: "walk", on: "floor", rel: 2530, dir: 1, timer: 0 }
  const t = W.step(s, world(), 0.1, rnd(0.2))
  assert.equal(t.mode, "walk"); assert.equal(t.dir, -1); assert.ok(t.x <= 2535)
})

test("step: a long frame is clamped", () => {
  const s = { x: 300, y: 0, vx: 0, vy: 0, mode: "fall", on: "", rel: 0, dir: 1, timer: 0 }
  const t = W.step(s, world(), 5, rnd(0.5))
  assert.ok(t.y < 20)
})
