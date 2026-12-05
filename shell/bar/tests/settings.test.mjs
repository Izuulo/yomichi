import { test } from "node:test"
import assert from "node:assert/strict"
import { lib, plain } from "./load.mjs"
const S = lib("settings")
const M = lib("modules")

test("defaults match waybar's layout", () => {
  const d = plain(S.defaults())
  assert.deepStrictEqual(d.left, ["workspaces", "cpu", "memory", "gpu", "media", "cava"])
  assert.deepStrictEqual(d.right, ["tray", "network", "volume", "bluetooth", "notifications", "display", "clock"])
  assert.equal(d.lgBar, false)
})

test("normalize drops unknown and duplicate ids", () => {
  const n = plain(S.normalize({ left: ["cpu", "nope", "cpu"], right: ["cpu", "clock", 4] }))
  assert.deepStrictEqual(n.left, ["cpu"])
  assert.deepStrictEqual(n.right, ["clock"])
})

test("normalize of garbage gives defaults", () => {
  assert.deepStrictEqual(plain(S.normalize(null)), plain(S.defaults()))
  assert.deepStrictEqual(plain(S.normalize({ lgBar: "yes" })).lgBar, false)
})

test("empty lists stay empty (everything off is allowed)", () => {
  const n = plain(S.normalize({ left: [], right: [] }))
  assert.deepStrictEqual(n.left, [])
  assert.deepStrictEqual(plain(S.hidden(n)), plain(M.ids()))
})

test("toggle turns a module off and back on at its default side", () => {
  let s = S.toggle(S.defaults(), "cpu")
  assert.ok(!plain(s).left.includes("cpu"))
  assert.ok(plain(S.hidden(s)).includes("cpu"))
  s = S.toggle(s, "cpu")
  assert.equal(plain(s).left.at(-1), "cpu")
  s = S.toggle(s, "power")
  assert.equal(plain(s).right.at(-1), "power")
})

test("move crosses between groups", () => {
  let s = S.normalize({ left: ["workspaces", "cpu"], right: ["clock"] })
  s = S.move(s, "cpu", 1)
  assert.deepStrictEqual(plain(s).left, ["workspaces"])
  assert.deepStrictEqual(plain(s).right, ["cpu", "clock"])
  s = S.move(s, "cpu", -1)
  assert.deepStrictEqual(plain(s).left, ["workspaces", "cpu"])
  s = S.move(s, "workspaces", -1)
  assert.deepStrictEqual(plain(s).left, ["workspaces", "cpu"])
})
