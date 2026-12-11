import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import { lib, plain } from "./load.mjs"
const E = lib("emoji")

const DATA = "😀 grinning face cheerful cheery face grin\n🔥 fire flame hot lit snapchat\n🧑‍🚒 firefighter fire engine\n¿? question upside down\n\n"

test("parse: glyph and name per line, skips blanks", () => {
  const e = plain(E.parse(DATA))
  assert.equal(e.length, 4)
  assert.deepStrictEqual(e[1], { glyph: "🔥", name: "fire flame hot lit snapchat" })
  assert.equal(e[3].glyph, "¿?")
})
test("search: exact first word beats longer names, glyph matches itself, empty term gives nothing", () => {
  const e = E.parse(DATA)
  const hits = plain(E.search(e, "fire", 10)).map(h => h.entry.glyph)
  assert.equal(hits[0], "🔥")
  assert.ok(hits.includes("🧑‍🚒"))
  assert.equal(E.search(e, "🔥", 5)[0].entry.glyph, "🔥")
  assert.equal(E.search(e, "", 5).length, 0)
  assert.equal(E.search(e, "zzzzq", 5).length, 0)
})
test("title: first four words", () => {
  assert.equal(E.title({ glyph: "x", name: "grinning face cheerful cheery face grin" }), "grinning face cheerful cheery")
})
test("the bundled emojis.txt parses to thousands of entries with a glyph and name on most lines", () => {
  const all = E.parse(fs.readFileSync(new URL("../plugins/emoji/emojis.txt", import.meta.url), "utf8"))
  assert.ok(all.length > 5000)
  assert.ok(all.filter(x => x.name).length > all.length * 0.95)
})
test("parse drops Nerd Font glyph names; shorter names win ties", () => {
  const e = E.parse("🔥 fire af burn flame\n nf-fa-fire\n🧯 fire extinguisher extinguish extinguisher\n")
  assert.equal(e.length, 2)
  assert.equal(E.search(e, "fire", 5)[0].entry.glyph, "🔥")
})
test("order: the smileys come first, the symbols before them go to the end", () => {
  const e = E.parse("¿? question\n← left arrow\n😀 grinning face\n🔥 fire\n")
  assert.deepStrictEqual(plain(E.order(e)).map(x => x.glyph), ["😀", "🔥", "¿?", "←"])
  assert.equal(E.order(E.parse("🔥 fire\n")).length, 1)
})
