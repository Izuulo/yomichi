import { test } from "node:test"
import assert from "node:assert/strict"
import { lib, plain } from "./load.mjs"
const R = lib("rank")

const apps = { plugin: "apps", section: "Applications", order: 10, weight: 1,
  items: [{ id: "a1", title: "Firefox", score: 0.95 }, { id: "a2", title: "Firewall", score: 0.92 }] }
const files = { plugin: "files", section: "Files", order: 40, weight: 1,
  items: [{ id: "f1", title: "firewall-notes.md", score: 0.6 }] }
const web = { plugin: "web", section: "Web", order: 99, weight: 1,
  items: [{ id: "w", title: "Search the web", score: 0.01, noTop: true }] }

const lines = v => v.rows.map(r => r.kind === "header" ? "# " + r.title : v.items[r.index].title)

test("top hit first, not repeated, sections in order", () => {
  const v = R.merge([web, files, apps], {})
  assert.deepStrictEqual(plain(lines(v)), ["# Top Hit", "Firefox", "# Applications", "Firewall",
    "# Files", "firewall-notes.md", "# Web", "Search the web"])
  assert.equal(v.top, 0)
  assert.equal(v.items[0].plugin, "apps")
  assert.equal(v.items[0].top, true)
})
test("weight decides the top hit", () => {
  const calc = { plugin: "calc", section: "Calculator", order: 20, weight: 1.2, items: [{ id: "c", title: "48", score: 1 }] }
  const v = R.merge([apps, calc], {})
  assert.equal(v.items[v.top].title, "48")
})
test("no top hit below minTop", () => {
  const weak = { plugin: "files", section: "Files", order: 40, items: [{ id: "f", title: "x", score: 0.3 }] }
  const v = R.merge([weak], { minTop: 0.5 })
  assert.equal(v.top, -1)
  assert.deepStrictEqual(plain(lines(v)), ["# Files", "x"])
})
test("noTop items never become the top hit", () => assert.equal(R.merge([web], {}).top, -1))
test("perSection caps each section, best first", () => {
  const many = { plugin: "files", section: "Files", order: 40, items: [0.1, 0.3, 0.2, 0.4].map((s, i) => ({ id: "f" + i, title: "f" + i, score: s })) }
  const v = R.merge([many], { perSection: 2, minTop: 0.9 })
  assert.deepStrictEqual(plain(lines(v)), ["# Files", "f3", "f1"])
})
test("empty groups give nothing", () => assert.deepStrictEqual(plain(R.merge([], {})), { items: [], rows: [], top: -1 }))
test("items whose score is not a finite number are dropped", () => {
  const bad = { plugin: "bad", section: "Bad", order: 5, weight: 1,
    items: [{ id: "n", title: "nan", score: NaN }, { id: "u", title: "undef" }, { id: "s", title: "str", score: "0.9" },
      { id: "i", title: "inf", score: Infinity }, { id: "ok", title: "fine", score: 0.7 }] }
  const v = R.merge([bad, apps], {})
  assert.deepStrictEqual(plain(lines(v)), ["# Top Hit", "Firefox", "# Bad", "fine", "# Applications", "Firewall"])
})
