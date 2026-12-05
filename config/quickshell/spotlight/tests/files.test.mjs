import { test } from "node:test"
import assert from "node:assert/strict"
import { lib, plain } from "./load.mjs"
const F = lib("files")
const H = "/home/u"

test("visible files beat hidden ones; dir uses ~; non-matches dropped", () => {
  const r = F.rankPaths([H + "/.config/app/notes.md", H + "/Documents/notes.md", H + "/Downloads/photo.png", ""], "notes", H)
  assert.deepStrictEqual(plain(r.map(x => x.path)), [H + "/Documents/notes.md", H + "/.config/app/notes.md"])
  assert.equal(r[0].dir, "~/Documents")
  assert.equal(r[0].name, "notes.md")
})
test("multi-word terms match across the path", () => {
  const r = F.rankPaths([H + "/Documents/projects/notes.md", H + "/Music/notes.md"], "proj notes", H)
  assert.equal(r.length, 1)
  assert.equal(r[0].path, H + "/Documents/projects/notes.md")
})
test("kinds and icons", () => {
  assert.equal(F.kindOf("a.PNG"), "image")
  assert.equal(F.kindOf("init.lua"), "text")
  assert.equal(F.kindOf("paper.pdf"), "pdf")
  assert.equal(F.kindOf("Documents"), "other")   // no extension: unknown until stat says directory
  assert.equal(F.kindOf("README"), "other")
  assert.equal(F.kindOf(".bashrc"), "other")
  assert.equal(F.kindOf("game.iso"), "other")
  assert.equal(F.iconFor("folder"), "folder")
  assert.equal(F.iconFor("image"), "image-x-generic")
})
test("humanSize", () => {
  assert.equal(F.humanSize(512), "512 B")
  assert.equal(F.humanSize(1536), "1.5 KB")
  assert.equal(F.humanSize(5 * 1024 * 1024), "5.0 MB")
})
