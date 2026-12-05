import { test } from "node:test"
import assert from "node:assert/strict"
import { lib, plain } from "./load.mjs"
const U = lib("usage")
const DAY = 86400000

test("bump counts and stamps without mutating", () => {
  const before = {}
  const after = U.bump(before, "app:kitty", 1000)
  assert.deepStrictEqual(plain(after), { "app:kitty": { n: 1, t: 1000 } })
  assert.deepStrictEqual(before, {})
  assert.equal(U.bump(after, "app:kitty", 2000)["app:kitty"].n, 2)
})
test("unknown key gives no boost", () => assert.equal(U.boost({}, "x", 0), 0))
test("one launch today boosts 0.11", () =>
  assert.ok(Math.abs(U.boost({ a: { n: 1, t: 0 } }, "a", 1000) - 0.11) < 1e-9))
test("boost is capped at 0.3", () => assert.equal(U.boost({ a: { n: 999, t: 0 } }, "a", 0), 0.3))
test("old launches count less", () =>
  assert.ok(U.boost({ a: { n: 5, t: 0 } }, "a", 40 * DAY) < U.boost({ a: { n: 5, t: 0 } }, "a", 0)))
test("corrupt entries give no boost and restart on bump", () => {
  const bad = { a: { n: "x" }, b: 5, c: { n: 2 } }
  for (const k of ["a", "b", "c"]) assert.equal(U.boost(bad, k, 0), 0)
  assert.deepStrictEqual(plain(U.bump(bad, "a", 7)).a, { n: 1, t: 7 })
})
