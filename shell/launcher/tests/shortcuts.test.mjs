import { test } from "node:test"
import assert from "node:assert/strict"
import { lib, plain } from "./load.mjs"
const K = lib("shortcuts")

const SC = [
  { keyword: "gh", name: "GitHub", type: "url", target: "https://github.com", search: "https://github.com/search?q={query}" },
  { keyword: "ff", name: "Firefox", type: "app", target: "firefox.desktop" },
  { keyword: "top", name: "btop", type: "command", target: "kitty -e btop" },
  { keyword: "man", name: "Man page", type: "command", target: "kitty -e man {query}" },
  { keyword: "wiki", name: "Wikipedia", type: "url", target: "https://wikipedia.org" },
]
const m = t => plain(K.match(SC, t))

test("exact keyword opens it with score 1", () => {
  const r = m("gh")
  assert.equal(r.length, 1)
  assert.equal(r[0].title, "Open GitHub")
  assert.equal(r[0].score, 1)
  assert.equal(r[0].kind, "url")
  assert.equal(r[0].run, "https://github.com")
  assert.equal(r[0].key, "sc:gh")
})
test("keywords are case-insensitive", () => assert.equal(m("GH")[0].title, "Open GitHub"))
test("keyword + text searches with the search URL, percent-encoded", () => {
  const r = m("gh a&b c")
  assert.equal(r.length, 1)
  assert.equal(r[0].title, "Search GitHub for “a&b c”")
  assert.equal(r[0].run, "https://github.com/search?q=a%26b%20c")
  assert.equal(r[0].score, 1)
  assert.equal(r[0].key, "sc:gh")
})
test("keyword + text without a search template gives nothing", () => assert.deepStrictEqual(m("wiki rust"), []))
test("command with {query}: shell-quoted search, and open with empty text", () => {
  assert.equal(m("man it's")[0].run, "kitty -e man 'it'\\''s'")
  assert.equal(m("man")[0].run, "kitty -e man ''")
  assert.equal(m("top")[0].run, "kitty -e btop")
})
test("apps run by desktop id without .desktop", () => assert.equal(m("ff")[0].run, "firefox"))
test("a keyword prefix scores 0.6", () => {
  const r = m("wik")
  assert.equal(r[0].title, "Open Wikipedia")
  assert.ok(r[0].score >= 0.6 && r[0].score < 1)
})
test("name matches score below exact", () => {
  const r = m("github")
  assert.equal(r[0].title, "Open GitHub")
  assert.ok(r[0].score > 0.5 && r[0].score < 1)
})
test("weak or no matches give nothing", () => {
  assert.deepStrictEqual(m(""), [])
  assert.deepStrictEqual(m("zzz"), [])
  assert.deepStrictEqual(K.match(undefined, "gh").length, 0)
})
test("expand", () => {
  assert.equal(K.expand("u?q={query}&x={query}", "a b", "url"), "u?q=a%20b&x=a%20b")
  assert.equal(K.expand("echo {query}", "$(rm)", "command"), "echo '$(rm)'")
})
