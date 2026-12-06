import { test } from "node:test"
import assert from "node:assert/strict"
import { lib, plain } from "./load.mjs"
const E = lib("edit")

const bars = () => ({ "DP-3": { left: ["workspaces", "cpu"], right: ["network", "clock"] } })

test("newBar adds an empty bar once, removeBar takes it away", () => {
  const n = plain(E.newBar(bars(), "DP-1"))
  assert.deepStrictEqual(n["DP-1"], { left: [], right: [] })
  assert.deepStrictEqual(plain(E.newBar(n, "DP-3"))["DP-3"], bars()["DP-3"])
  assert.equal(plain(E.removeBar(n, "DP-1"))["DP-1"], undefined)
})

test("add inserts at the index, clamped, and never mutates its input", () => {
  const b = bars()
  assert.deepStrictEqual(plain(E.add(b, "DP-3", "gpu", "left", 1))["DP-3"].left, ["workspaces", "gpu", "cpu"])
  assert.deepStrictEqual(plain(E.add(b, "DP-3", "gpu", "right", 99))["DP-3"].right, ["network", "clock", "gpu"])
  assert.deepStrictEqual(plain(E.add(b, "DP-3", "gpu", "left", -3))["DP-3"].left, ["gpu", "workspaces", "cpu"])
  assert.deepStrictEqual(b, bars())
})

test("add creates the bar of a monitor that has none", () => {
  assert.deepStrictEqual(plain(E.add(bars(), "DP-1", "clock", "right", 0))["DP-1"], { left: [], right: ["clock"] })
})

test("add of a module already on that bar moves it (index counted without it)", () => {
  const n = plain(E.add(bars(), "DP-3", "workspaces", "right", 1))["DP-3"]
  assert.deepStrictEqual(n, { left: ["cpu"], right: ["network", "workspaces", "clock"] })
  const m = plain(E.add(bars(), "DP-3", "network", "right", 2))["DP-3"]
  assert.deepStrictEqual(m.right, ["clock", "network"])
})

test("spacers repeat; unknown ids and bad sides change nothing", () => {
  let b = E.add(bars(), "DP-3", "spacer", "left", 0)
  b = plain(E.add(b, "DP-3", "spacer", "left", 0))
  assert.deepStrictEqual(b["DP-3"].left, ["spacer", "spacer", "workspaces", "cpu"])
  assert.deepStrictEqual(plain(E.add(bars(), "DP-3", "nope", "left", 0)), bars())
  assert.deepStrictEqual(plain(E.add(bars(), "DP-3", "gpu", "middle", 0)), bars())
})

test("remove takes the slot at side/index; out of range changes nothing", () => {
  assert.deepStrictEqual(plain(E.remove(bars(), "DP-3", "right", 0))["DP-3"].right, ["clock"])
  assert.deepStrictEqual(plain(E.remove(bars(), "DP-3", "right", 5)), bars())
  assert.deepStrictEqual(plain(E.remove(bars(), "DP-1", "left", 0)), bars())
})

test("move within a side, across the middle, and back", () => {
  const a = plain(E.move(bars(), { mon: "DP-3", side: "left", index: 0 }, { mon: "DP-3", side: "left", index: 1 }))
  assert.deepStrictEqual(a["DP-3"].left, ["cpu", "workspaces"])
  const b = plain(E.move(bars(), { mon: "DP-3", side: "left", index: 1 }, { mon: "DP-3", side: "right", index: 0 }))
  assert.deepStrictEqual(b["DP-3"], { left: ["workspaces"], right: ["cpu", "network", "clock"] })
  const c = plain(E.move(b, { mon: "DP-3", side: "right", index: 0 }, { mon: "DP-3", side: "left", index: 1 }))
  assert.deepStrictEqual(c["DP-3"], bars()["DP-3"])
})

test("move to another monitor, with or without a bar there", () => {
  const a = plain(E.move(bars(), { mon: "DP-3", side: "right", index: 1 }, { mon: "DP-1", side: "right", index: 0 }))
  assert.deepStrictEqual(a["DP-3"].right, ["network"])
  assert.deepStrictEqual(a["DP-1"], { left: [], right: ["clock"] })
})

test("add of a module already on that bar, mid-list", () => {
  const b = () => ({ "DP-3": { left: [], right: ["network", "clock", "cpu"] } })
  assert.deepStrictEqual(plain(E.add(b(), "DP-3", "network", "right", 1))["DP-3"].right, ["network", "clock", "cpu"])
  assert.deepStrictEqual(plain(E.add(b(), "DP-3", "network", "right", 2))["DP-3"].right, ["clock", "network", "cpu"])
  assert.deepStrictEqual(plain(E.add(b(), "DP-3", "cpu", "right", 0))["DP-3"].right, ["cpu", "network", "clock"])
})

test("move to a missing monitor changes nothing", () => {
  assert.deepStrictEqual(plain(E.move(bars(), { mon: "DP-3", side: "left", index: 0 }, { mon: undefined, side: "left", index: 0 })), bars())
})

test("move onto a bar that already has the module replaces that copy", () => {
  const two = { "DP-3": { left: ["cpu"], right: ["clock"] }, "DP-1": { left: ["clock", "cpu"], right: [] } }
  const n = plain(E.move(two, { mon: "DP-3", side: "right", index: 0 }, { mon: "DP-1", side: "left", index: 2 }))
  assert.deepStrictEqual(n["DP-3"], { left: ["cpu"], right: [] })
  assert.deepStrictEqual(n["DP-1"], { left: ["cpu", "clock"], right: [] })
})

test("move from a bad place changes nothing", () => {
  assert.deepStrictEqual(plain(E.move(bars(), { mon: "DP-3", side: "left", index: 9 }, { mon: "DP-3", side: "right", index: 0 })), bars())
  assert.deepStrictEqual(plain(E.move(bars(), { mon: "X", side: "left", index: 0 }, { mon: "DP-3", side: "right", index: 0 })), bars())
})

test("available lists modules not on that monitor's bar, in registry order", () => {
  const av = plain(E.available(bars(), "DP-3"))
  assert.ok(!av.includes("cpu") && !av.includes("clock"))
  assert.ok(av.includes("gpu") && av.includes("power"))
  assert.ok(av.indexOf("gpu") < av.indexOf("power"))
  assert.ok(plain(E.available(bars(), "DP-1")).includes("clock"))
  const after = plain(E.available(E.remove(bars(), "DP-3", "left", 1), "DP-3"))
  assert.ok(after.includes("cpu"))
})

test("dropIndex: side by the middle, index by slot centres", () => {
  const slots = [{ side: "left", center: 40 }, { side: "left", center: 100 },
                 { side: "right", center: 900 }, { side: "right", center: 960 }]
  assert.deepStrictEqual(plain(E.dropIndex(slots, 500, 10)), { side: "left", index: 0 })
  assert.deepStrictEqual(plain(E.dropIndex(slots, 500, 70)), { side: "left", index: 1 })
  assert.deepStrictEqual(plain(E.dropIndex(slots, 500, 499)), { side: "left", index: 2 })
  assert.deepStrictEqual(plain(E.dropIndex(slots, 500, 501)), { side: "right", index: 0 })
  assert.deepStrictEqual(plain(E.dropIndex(slots, 500, 930)), { side: "right", index: 1 })
  assert.deepStrictEqual(plain(E.dropIndex(slots, 500, 2000)), { side: "right", index: 2 })
  assert.deepStrictEqual(plain(E.dropIndex([], 500, 20)), { side: "left", index: 0 })
})
