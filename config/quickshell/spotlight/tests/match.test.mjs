import { test } from "node:test"
import assert from "node:assert/strict"
import { lib } from "./load.mjs"
const M = lib("match")

test("exact match (any case) scores 1", () => assert.equal(M.score("kitty", "Kitty"), 1))
test("prefix beats substring", () => assert.ok(M.score("fire", "Firefox") > M.score("fox", "Firefox")))
test("shorter text wins between two prefix matches", () =>
  assert.ok(M.score("fire", "Firefox") > M.score("fire", "Firewall Configuration")))
test("word start scores at least 0.75", () => assert.ok(M.score("code", "Visual Studio Code") >= 0.75))
test("words split on ; too (desktop keywords)", () => assert.ok(M.score("web", "browser;internet;web") >= 0.75))
test("initials score 0.7", () => assert.equal(M.score("vsc", "Visual Studio Code"), 0.7))
test("subsequence is weak but non-zero", () => {
  const s = M.score("ffx", "firefox")
  assert.ok(s > 0 && s < 0.5)
})
test("no match is 0", () => assert.equal(M.score("xyz", "Firefox"), 0))
test("empty query is 0", () => assert.equal(M.score("", "Firefox"), 0))
test("best: first field full weight, later fields x0.8", () => {
  assert.equal(M.best("web", ["Brave", "Web Browser"]), 0.8 * M.score("web", "Web Browser"))
  assert.equal(M.best("brave", ["Brave", "Web Browser"]), 1)
  assert.equal(M.best("brave", [null, ""]), 0)
})
