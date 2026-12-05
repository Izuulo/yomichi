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
test("parseStat splits `stat -c %F%n` lines into path + isDir", () => {
  const r = F.parseStat("directory" + H + "/Pictures\nregular file" + H + "/a b.md\n\nsymbolic link" + H + "/x\n")
  assert.deepStrictEqual(plain(r.paths), [H + "/Pictures", H + "/a b.md", H + "/x"])
  assert.equal(r.dirs[H + "/Pictures"], true)
  assert.equal(r.dirs[H + "/a b.md"], undefined)
})
test("fileIcon: theme names (macOS-style themes have these), special folders", () => {
  assert.equal(F.fileIcon(H + "/Pictures", true, H), "folder-pictures")
  assert.equal(F.fileIcon(H + "/Downloads", true, H), "folder-download")
  assert.equal(F.fileIcon(H + "/Desktop", true, H), "user-desktop")
  assert.equal(F.fileIcon(H, true, H), "user-home")
  assert.equal(F.fileIcon(H + "/Documents/projects", true, H), "folder")
  assert.equal(F.fileIcon(H + "/notes.md", false, H), "text-markdown")
  assert.equal(F.fileIcon(H + "/a.PDF", false, H), "application-pdf")
  assert.equal(F.fileIcon(H + "/a.png", false, H), "image-png")
  assert.equal(F.fileIcon(H + "/a.webp", false, H), "image-x-generic")
  assert.equal(F.fileIcon(H + "/song.flac", false, H), "audio-x-generic")
  assert.equal(F.fileIcon(H + "/clip.mkv", false, H), "video-x-generic")
  assert.equal(F.fileIcon(H + "/x.tar.zst", false, H), "application-x-archive")
  assert.equal(F.fileIcon(H + "/run.sh", false, H), "text-x-script")
  assert.equal(F.fileIcon(H + "/README", false, H), "text-x-generic")
})
