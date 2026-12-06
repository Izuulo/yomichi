// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import { load, plain } from "../../../tests/load.mjs"

const D = load(new URL("../dex.js", import.meta.url).pathname)
const DEX = JSON.parse(fs.readFileSync(new URL("./fixtures/dex.json", import.meta.url), "utf8"))

test("search by name, best first, and by number", () => {
  assert.deepEqual(plain(D.search(DEX, "pi", 5)).map(r => r.id), [172, 25])
  assert.deepEqual(plain(D.search(DEX, "mime", 5)).map(r => r.id), [439, 122])
  assert.deepEqual(plain(D.search(DEX, "25", 5)), [{ id: 25, score: 1 }])
  assert.deepEqual(plain(D.search(DEX, "#025", 5)), [{ id: 25, score: 1 }])
  assert.deepEqual(plain(D.search(DEX, "", 5)), [])
  assert.equal(D.search(DEX, "e", 2).length, 2)
})

test("search can keep only species that may join", () => {
  assert.deepEqual(plain(D.search(DEX, "saur", 5, true)).map(r => r.id), [1])
})

test("base walks back to the first of the chain", () => {
  assert.equal(D.base(DEX, 3), 1)
  assert.equal(D.base(DEX, 26), 172)
  assert.equal(D.base(DEX, 133), 133)
  assert.equal(D.base(DEX, 9999), 9999)
})

test("line lists the chain from the base, with each step's level and how", () => {
  assert.deepEqual(plain(D.line(DEX, 2)), [[{ id: 1, level: 0, how: "" }], [{ id: 2, level: 16, how: "level" }],
                                          [{ id: 3, level: 32, how: "level" }]])
  assert.deepEqual(plain(D.line(DEX, 135)).map(stage => stage.map(s => s.id)), [[133], [134, 135]])
})

test("ids are sorted numbers; name and number formatting", () => {
  assert.deepEqual(plain(D.ids(DEX)).slice(0, 4), [1, 2, 3, 25])
  assert.equal(D.name(DEX, 25), "Pikachu")
  assert.equal(D.name(DEX, 9999), "#9999")
  assert.equal(D.number(25), "#025")
  assert.equal(D.number(1025), "#1025")
})

test("howText says what a non-level evolution needs", () => {
  assert.equal(D.howText({ level: 16, how: "level" }), "Lv 16")
  assert.equal(D.howText({ level: 30, how: "thunder-stone" }), "Lv 30 (Thunder Stone)")
  assert.equal(D.howText({ level: 20, how: "friendship" }), "Lv 20 (friendship)")
})

test("typeColor knows the 18 types", () => {
  assert.equal(D.typeColor("fire"), "#EE8130")
  assert.equal(D.typeColor("nope"), "#888888")
  assert.equal(Object.keys(D.TYPE_COLORS).length, 18)
})

test("typeOf: a type name, or the one type that starts with 3+ typed letters", () => {
  assert.equal(D.typeOf("fire"), "fire")
  assert.equal(D.typeOf("Ele"), "electric")
  assert.equal(D.typeOf("gr"), "")
  assert.equal(D.typeOf("g"), "")
  assert.equal(D.typeOf("pikachu"), "")
  assert.equal(D.typeOf(" water "), "water")
})

test("byType lists species of a type in id order", () => {
  assert.deepEqual(plain(D.byType(DEX, "grass", 12)).map(r => r.id), [1, 2, 3])
  assert.deepEqual(plain(D.byType(DEX, "grass", 2)).map(r => r.id), [1, 2])
  assert.deepEqual(plain(D.byType(DEX, "", 5)), [])
})

test("needsTopUp: true for a dex built before catch rates", () => {
  assert.equal(D.needsTopUp({ 1: { name: "Bulbasaur", types: ["grass"], from: null, evolves: [] } }), true)
  assert.equal(D.needsTopUp({}), false)
  assert.equal(D.needsTopUp(null), false)
  assert.equal(D.needsTopUp({ 1: { name: "Bulbasaur", captureRate: 45, legendary: false, mythical: false, stats: [45, 49, 49, 65, 65, 45], learn: [] } }), false)
  assert.equal(D.needsTopUp({ 1: { captureRate: 45 }, 2: { name: "Ivysaur" } }), true)
})

test("needsTopUp: true for a dex built before base stats", () => {
  assert.equal(D.needsTopUp({ 1: { name: "Bulbasaur", captureRate: 45, legendary: false, mythical: false } }), true)
})

test("needsTopUp: true without learnsets or without moves.json", () => {
  const e = { name: "Bulbasaur", captureRate: 45, legendary: false, mythical: false, stats: [45, 49, 49, 65, 65, 45] }
  assert.equal(D.needsTopUp({ 1: e }), true)
  assert.equal(D.needsTopUp({ 1: { ...e, learn: [[1, 33]] } }), false)
  assert.equal(D.needsTopUp({ 1: { ...e, learn: [[1, 33]] } }, {}), true)
  assert.equal(D.needsTopUp({ 1: { ...e, learn: [[1, 33]] } }, { 33: { name: "Tackle" } }), false)
})
