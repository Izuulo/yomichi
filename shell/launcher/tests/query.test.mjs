import { test } from "node:test"
import assert from "node:assert/strict"
import { lib, plain } from "./load.mjs"
const Q = lib("query")
const P = { "=": "calc", "@": "windows" }

test("prefix routes to its plugin", () =>
  assert.deepStrictEqual(plain(Q.parse("=2+2", P)), { plugin: "calc", prefix: "=", term: "2+2" }))
test("prefix with spaces", () =>
  assert.deepStrictEqual(plain(Q.parse("@  kitty ", P)), { plugin: "windows", prefix: "@", term: "kitty" }))
test("no prefix = every plugin, trimmed", () =>
  assert.deepStrictEqual(plain(Q.parse("  fire ", P)), { plugin: "", prefix: "", term: "fire" }))
test("unknown first char is not a prefix", () => assert.equal(Q.parse("#x", P).plugin, ""))
test("empty", () => assert.deepStrictEqual(plain(Q.parse("", P)), { plugin: "", prefix: "", term: "" }))
