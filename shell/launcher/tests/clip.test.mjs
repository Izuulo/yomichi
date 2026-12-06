import { test } from "node:test"
import assert from "node:assert/strict"
import { lib, plain } from "./load.mjs"
const C = lib("clip")

const LIST = "199\t\"\n197\t  done. Writing a description  \n191\t[[ binary data 2 MiB png 1440x2560 ]]\n\n" +
             "12\tline one\\nline two\nbad line\n"

test("parse: id, raw line, text; images; skips junk", () => {
  const e = C.parse(LIST)
  assert.deepStrictEqual(plain(e.map(x => x.id)), ["199", "197", "191", "12"])
  assert.equal(e[1].line, "197\t  done. Writing a description  ")
  assert.equal(e[1].text, "  done. Writing a description  ")
  assert.equal(e[1].isImage, false)
  assert.equal(e[2].isImage, true)
  assert.equal(e[2].size, "2 MiB")
  assert.equal(e[2].mime, "png")
  assert.equal(e[2].w, 1440)
  assert.equal(e[2].h, 2560)
})
test("row: text title is the trimmed preview", () => {
  const r = C.row({ text: "  done. Writing  ", isImage: false })
  assert.equal(r.title, "done. Writing")
  assert.equal(r.subtitle, "Text")
  assert.equal(C.row({ text: "   ", isImage: false }).title, "(blank)")
})
test("stats: lines and chars of the decoded text", () => {
  assert.equal(C.stats("hello"), "5 chars")
  assert.equal(C.stats("a\nbc\n"), "2 lines · 5 chars")
  assert.equal(C.stats("x".repeat(1234)), "1234 chars")
})
test("row: image", () => {
  const r = C.row({ isImage: true, size: "2 MiB", mime: "png", w: 1440, h: 2560 })
  assert.equal(r.title, "Image")
  assert.equal(r.subtitle, "1440×2560 · PNG · 2 MiB")
  assert.equal(r.icon, "image-x-generic")
})
test("cachePath", () => {
  assert.equal(C.cachePath("/h", { id: "191", mime: "png" }), "/h/.cache/spotlight/clip/191.png")
  assert.equal(C.cachePath("/h", { id: "7", mime: "" }), "/h/.cache/spotlight/clip/7.img")
})
