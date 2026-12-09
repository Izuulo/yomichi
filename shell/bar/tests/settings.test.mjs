import { test } from "node:test"
import assert from "node:assert/strict"
import { lib, plain } from "./load.mjs"
const S = lib("settings")
const M = lib("modules")

const WAYBAR_L = ["workspaces", "cpu", "memory", "gpu", "media", "cava"]
const WAYBAR_R = ["tray", "network", "volume", "bluetooth", "notifications", "display", "clock"]

test("fallbackKey: none while a connected screen has a bar", () => {
  const bars = { "DP-3": { left: [], right: [] }, "DP-1": { left: [], right: [] } }
  assert.equal(S.fallbackKey(bars, ["DP-3", "DP-1"]), "")
  assert.equal(S.fallbackKey(bars, ["DP-1"]), "")
})

test("fallbackKey: the first saved bar when no connected screen has one", () => {
  const bars = { "DP-3": { left: ["cpu"], right: [] }, "DP-1": { left: [], right: [] } }
  assert.equal(S.fallbackKey(bars, ["eDP-1"]), "DP-3")
  assert.equal(S.fallbackKey({}, ["eDP-1"]), "")
  assert.equal(S.fallbackKey(bars, []), "")
})

test("normalize keeps monitorNames (strings only), defaults to {}", () => {
  assert.deepStrictEqual(plain(S.normalize({ bars: {} }, "DP-3")).monitorNames, {})
  const n = plain(S.normalize({ bars: {}, monitorNames: { "DP-3": "ASUS", "DP-1": 4, x: "" } }, "DP-3"))
  assert.deepStrictEqual(n.monitorNames, { "DP-3": "ASUS" })
})

test("defaults: one bar on the given monitor with waybar's layout", () => {
  const d = plain(S.defaults("HDMI-A-1"))
  assert.deepStrictEqual(Object.keys(d.bars), ["HDMI-A-1"])
  assert.deepStrictEqual(d.bars["HDMI-A-1"].left, WAYBAR_L)
  assert.deepStrictEqual(d.bars["HDMI-A-1"].right, WAYBAR_R)
})

test("normalize of garbage gives defaults on main", () => {
  assert.deepStrictEqual(plain(S.normalize(null, "DP-3")), plain(S.defaults("DP-3")))
  assert.deepStrictEqual(plain(S.normalize({ bars: "x" }, "DP-3")).bars, plain(S.defaults("DP-3")).bars)
})

test("normalize drops unknown and duplicate ids per bar, bars are independent", () => {
  const n = plain(S.normalize({ bars: {
    "DP-3": { left: ["cpu", "nope", "cpu"], right: ["cpu", "clock", 4] },
    "DP-1": { left: ["cpu"], right: [] } } }, "DP-3"))
  assert.deepStrictEqual(n.bars["DP-3"], { left: ["cpu"], right: ["clock"] })
  assert.deepStrictEqual(n.bars["DP-1"], { left: ["cpu"], right: [] })
})

test("an explicitly empty bar map is kept (no bar anywhere is allowed)", () => {
  assert.deepStrictEqual(plain(S.normalize({ bars: {} }, "DP-3")).bars, {})
})

test("migrates schema 1: lists to main, the LG bar to its old monitor", () => {
  const n = plain(S.normalize({ left: ["workspaces", "cpu"], right: ["clock"], lgBar: true,
                                lgModules: ["workspaces", "clock", "cpu"], trayHidden: ["a"] }, "DP-3"))
  assert.deepStrictEqual(n.bars["DP-3"], { left: ["workspaces", "cpu"], right: ["clock"] })
  assert.deepStrictEqual(n.bars["DP-1"], { left: ["workspaces", "cpu"], right: ["clock"] })
  assert.deepStrictEqual(n.trayHidden, ["a"])
  assert.equal(n.left, undefined)
  const off = plain(S.normalize({ left: ["cpu"], right: [], lgBar: false }, "DP-3"))
  assert.deepStrictEqual(Object.keys(off.bars), ["DP-3"])
})

test("hidden lists the modules not on that bar", () => {
  const s = S.normalize({ bars: { "DP-3": { left: [], right: [] } } }, "DP-3")
  assert.deepStrictEqual(plain(S.hidden(s, "DP-3")), plain(M.ids()))
  assert.deepStrictEqual(plain(S.hidden(s, "DP-9")), plain(M.ids()))
})

test("place moves within and across groups, and adds from the shelf", () => {
  let s = S.normalize({ bars: { m: { left: ["workspaces", "cpu", "gpu"], right: ["clock"] } } }, "m")
  s = S.place(s, "m", "gpu", "left", 0)
  assert.deepStrictEqual(plain(s).bars.m.left, ["gpu", "workspaces", "cpu"])
  s = S.place(s, "m", "cpu", "right", 1)
  assert.deepStrictEqual(plain(s).bars.m, { left: ["gpu", "workspaces"], right: ["clock", "cpu"] })
  s = S.place(s, "m", "power", "right", 99)
  assert.deepStrictEqual(plain(s).bars.m.right, ["clock", "cpu", "power"])
  // moving later in the same group: index counts the list without the dragged item
  s = S.place(s, "m", "gpu", "left", 1)
  assert.deepStrictEqual(plain(s).bars.m.left, ["workspaces", "gpu"])
})

test("remove and setBar", () => {
  let s = S.normalize({ bars: { m: { left: ["cpu"], right: ["clock"] } } }, "m")
  s = S.remove(s, "m", "cpu")
  assert.deepStrictEqual(plain(s).bars.m.left, [])
  s = S.setBar(s, "n", true)
  assert.deepStrictEqual(plain(s).bars.n, { left: WAYBAR_L, right: WAYBAR_R })
  s = S.setBar(s, "m", false)
  assert.deepStrictEqual(Object.keys(plain(s).bars), ["n"])
  s = S.setBar(s, "n", true)   // already on: unchanged
  assert.deepStrictEqual(plain(s).bars.n.left, WAYBAR_L)
})

test("extras (spacer / stretch / separator) survive normalize and may repeat", () => {
  const n = plain(S.normalize({ bars: { m: { left: ["cpu", "spacer", "spacer", "separator"], right: ["stretch", "clock", "stretch"] } } }, "m"))
  assert.deepStrictEqual(n.bars.m, { left: ["cpu", "spacer", "spacer", "separator"], right: ["stretch", "clock", "stretch"] })
  assert.ok(!plain(S.hidden(S.normalize(n, "m"), "m")).includes("spacer"))
})

test("setModule adds to the module's default side and removes it", () => {
  let s = S.normalize({ bars: { m: { left: ["cpu"], right: ["clock"] } } }, "m")
  s = S.setModule(s, "m", "gpu", true)
  s = S.setModule(s, "m", "power", true)
  assert.deepStrictEqual(plain(s).bars.m, { left: ["cpu", "gpu"], right: ["clock", "power"] })
  s = S.setModule(s, "m", "gpu", true)   // already on: unchanged
  assert.deepStrictEqual(plain(s).bars.m.left, ["cpu", "gpu"])
  s = S.setModule(s, "m", "cpu", false)
  assert.deepStrictEqual(plain(s).bars.m.left, ["gpu"])
  s = S.setModule(s, "m", "spacer", true)   // not a module: ignored
  assert.deepStrictEqual(plain(s).bars.m.left, ["gpu"])
})

test("addExtra appends to the end of the left group; removeAt removes one slot", () => {
  let s = S.normalize({ bars: { m: { left: ["cpu"], right: ["clock"] } } }, "m")
  s = S.addExtra(s, "m", "spacer")
  s = S.addExtra(s, "m", "spacer")
  s = S.addExtra(s, "m", "cpu")   // modules go through setModule
  assert.deepStrictEqual(plain(s).bars.m.left, ["cpu", "spacer", "spacer"])
  s = S.removeAt(s, "m", "left", 1)
  assert.deepStrictEqual(plain(s).bars.m.left, ["cpu", "spacer"])
  s = S.removeAt(s, "m", "right", 5)   // out of range: unchanged
  assert.deepStrictEqual(plain(s).bars.m.right, ["clock"])
})

test("move steps one slot and crosses the middle between left and right", () => {
  let s = S.normalize({ bars: { m: { left: ["workspaces", "cpu"], right: ["clock", "power"] } } }, "m")
  s = S.move(s, "m", "left", 0, 1)
  assert.deepStrictEqual(plain(s).bars.m.left, ["cpu", "workspaces"])
  s = S.move(s, "m", "left", 1, 1)    // last on the left -> first on the right
  assert.deepStrictEqual(plain(s).bars.m, { left: ["cpu"], right: ["workspaces", "clock", "power"] })
  s = S.move(s, "m", "right", 0, -1)  // and back
  assert.deepStrictEqual(plain(s).bars.m, { left: ["cpu", "workspaces"], right: ["clock", "power"] })
  s = S.move(s, "m", "left", 0, -1)   // already first: unchanged
  s = S.move(s, "m", "right", 1, 1)   // already last: unchanged
  assert.deepStrictEqual(plain(s).bars.m, { left: ["cpu", "workspaces"], right: ["clock", "power"] })
})

test("edit.wiggle defaults on and only a stored false turns it off", () => {
  assert.equal(plain(S.defaults("m")).edit.wiggle, true)
  assert.equal(plain(S.normalize({ bars: {} }, "m")).edit.wiggle, true)
  assert.equal(plain(S.normalize({ bars: {}, edit: { wiggle: "no" } }, "m")).edit.wiggle, true)
  assert.equal(plain(S.normalize({ bars: {}, edit: { wiggle: false } }, "m")).edit.wiggle, false)
})

test("bar look: defaults strip + frame + 0.82 glass", () => {
  assert.deepStrictEqual(plain(S.defaults("DP-3")).bar, { style: "strip", frame: true, glass: 0.82, outline: true, scale: 1, position: "top" })
  assert.deepStrictEqual(plain(S.normalize({ bars: {} }, "DP-3")).bar, { style: "strip", frame: true, glass: 0.82, outline: true, scale: 1, position: "top" })
})

test("bar look: keeps valid values, cleans the rest", () => {
  assert.deepStrictEqual(plain(S.normalize({ bars: {}, bar: { style: "pills", frame: false, glass: 0.6, outline: false } }, "DP-3")).bar,
    { style: "pills", frame: false, glass: 0.6, outline: false, scale: 1, position: "top" })
  assert.deepStrictEqual(plain(S.normalize({ bars: {}, bar: { style: "wobbly", frame: "no", glass: 0.1 } }, "DP-3")).bar,
    { style: "strip", frame: true, glass: 0.35, outline: true, scale: 1, position: "top" })
  assert.equal(plain(S.normalize({ bars: {}, bar: { glass: 3 } }, "DP-3")).bar.glass, 1)
  assert.equal(plain(S.normalize({ bars: {}, bar: { glass: "x" } }, "DP-3")).bar.glass, 0.82)
  assert.deepStrictEqual(plain(S.normalize({ bars: {}, bar: [] }, "DP-3")).bar, { style: "strip", frame: true, glass: 0.82, outline: true, scale: 1, position: "top" })
})

test("cleanLook: scale defaults to 1 and is clamped to 0.8..1.5", () => {
  assert.equal(S.cleanLook(null).scale, 1)
  assert.equal(S.cleanLook({ scale: "big" }).scale, 1)
  assert.equal(S.cleanLook({ scale: NaN }).scale, 1)
  assert.equal(S.cleanLook({ scale: 0.2 }).scale, 0.8)
  assert.equal(S.cleanLook({ scale: 9 }).scale, 1.5)
  assert.equal(S.cleanLook({ scale: 1.25 }).scale, 1.25)
})

test("cleanLook: position is one of POSITIONS, else top", () => {
  assert.equal(S.cleanLook(null).position, "top")
  assert.equal(S.cleanLook({ position: "top" }).position, "top")
  assert.equal(S.cleanLook({ position: "sideways" }).position, "top")
  // not supported yet (pieces 2 and 3): falls back until POSITIONS grows
  assert.equal(S.cleanLook({ position: "bottom" }).position, S.POSITIONS.indexOf("bottom") >= 0 ? "bottom" : "top")
})

test("normalize keeps scale and position in bar", () => {
  const n = plain(S.normalize({ bars: {}, bar: { scale: 1.1, position: "top", glass: 0.5 } }, "DP-3"))
  assert.equal(n.bar.scale, 1.1)
  assert.equal(n.bar.position, "top")
  assert.equal(n.bar.glass, 0.5)
})
