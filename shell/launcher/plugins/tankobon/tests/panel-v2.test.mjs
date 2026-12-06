// node --test shell/launcher/plugins/tankobon/tests
// Panel v2: folders, completed shows, keywords, Tankobon's volume layout, the seasons bar.
import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import { load, plain } from "../../../tests/load.mjs"

const P = load(new URL("../panel.js", import.meta.url).pathname)
const json = name => JSON.parse(fs.readFileSync(new URL(`fixtures/${name}`, import.meta.url), "utf8"))

test("tabs: Folders asks for the anime and the manga folders; Anime and Manga don't", () => {
  assert.deepEqual(plain(P.tabCalls("/b/tq", "folders")), [["/b/tq", "folders", "anime"], ["/b/tq", "folders", "manga"]])
  assert.deepEqual(plain(P.tabCalls("/b/tq", "anime")), [["/b/tq", "library", "anime", "--sort", "activity", "--limit", "300"]])
})

test("folders: one list, a folder's anime and manga merged by id", () => {
  const manga = { v: 1, folders: [
    { id: 1, name: "Frieren", count: 1, covers: ["/covers/manga.webp"], items: [{ kind: "manga", id: 9, title: "Frieren (manga)" }] },
    { id: 5, name: "Seinen", count: 2, covers: [], items: [] }] }
  const rows = P.listRows("folders", [json("folders-anime.json"), manga], 0)
  assert.deepEqual(plain(rows.map(r => r.title)), ["Frieren", "Empty", "Seinen"])
  assert.equal(rows.some(r => r.header), false)
  assert.equal(rows[0].key, "folder:1")
  assert.equal(rows[0].folder.id, 1)
  assert.deepEqual(plain(rows[0].covers), ["/covers/specials.webp", "/covers/manga.webp"])
  assert.equal(rows[0].note, "2 shows")
  assert.equal(rows[1].note, "Empty")
  assert.equal(rows[0].selectable, true)
  const open = P.listRows("folders", [json("folders-anime.json"), manga], 0, 1)
  assert.deepEqual(plain(open.map(r => r.title)), ["Frieren", "Frieren Specials", "Frieren (manga)"])
  assert.deepEqual(plain(open.slice(1).map(r => r.kind)), ["anime", "manga"])
})

test("folders: an open folder lists its shows under a back header", () => {
  const rows = P.listRows("folders", [json("folders-anime.json"), json("folders-manga.json")], 0, 1)
  assert.deepEqual(plain(rows.map(r => r.title)), ["Frieren", "Frieren Specials"])
  assert.equal(rows[0].header, true)
  assert.equal(rows[0].back, true)
  assert.equal(rows[0].selectable, false)
  assert.equal(rows[1].kind, "anime")
  assert.deepEqual(plain(P.listRows("folders", [json("folders-anime.json"), json("folders-manga.json")], 0, 9)), [])
})

test("folders: Anime lists every show, filed or not", () => {
  const rows = P.listRows("anime", [json("library-anime.json")], 0)
  assert.deepEqual(plain(rows.map(r => r.title)), ["Frieren: Beyond Journey's End", "Frieren Specials", "Your Name"])
})

test("folders: without the folders command (old Tankobon) the tab is empty", () => {
  assert.deepEqual(plain(P.listRows("folders", [{ error: { kind: "usage" } }, { error: { kind: "usage" } }], 0)), [])
})

test("completed: done when every episode or chapter is", () => {
  assert.equal(P.isComplete({ progress: { done: 1, total: 1 } }), true)
  assert.equal(P.isComplete({ progress: { done: 12, total: 28 } }), false)
  assert.equal(P.isComplete({ progress: { done: 0, total: 0 } }), false)
  assert.equal(P.isComplete({}), false)
  const rows = P.listRows("anime", [json("library-anime.json")], 0)
  assert.deepEqual(plain(rows.map(r => r.done)), [false, false, true])
})

test("keywords: filter words come out of the text, the rest is searched", () => {
  const k = P.keywords("tv completed frieren")
  assert.deepEqual(plain(k.filters.map(f => f.label)), ["TV", "Completed"])
  assert.equal(k.words, "frieren")
  assert.deepEqual(plain(P.keywords("Movie").filters.map(f => f.label)), ["Movie"])
  assert.equal(P.keywords("frieren").filters.length, 0)
  assert.equal(P.keywords("frieren").words, "frieren")
  // a keyword only counts as a whole word
  assert.equal(P.keywords("tvs").filters.length, 0)
})

test("keywords: filters AND together and words match the title or subtitle", () => {
  const items = json("library-anime.json").items.concat(json("library-manga.json").items)
  const t = q => plain(P.filterLibrary(items, P.keywords(q)).map(i => i.title))
  assert.deepEqual(t("movie"), ["Your Name"])
  assert.deepEqual(t("completed"), ["Your Name"])
  assert.deepEqual(t("tv"), ["Frieren: Beyond Journey's End"])
  assert.deepEqual(t("airing"), ["Frieren: Beyond Journey's End", "Berserk"])
  assert.deepEqual(t("airing manga"), ["Berserk"])
  assert.deepEqual(t("watching"), ["Frieren: Beyond Journey's End", "Berserk"])
  assert.deepEqual(t("unstarted"), ["Frieren Specials"])
  assert.deepEqual(t("finished kimi"), ["Your Name"])
  assert.deepEqual(t("movie tv"), [])
})

test("keywords: the filtered list has one header naming the filters", () => {
  const items = json("library-anime.json").items
  const rows = P.filteredList(items, P.keywords("completed"))
  assert.equal(rows[0].header, true)
  assert.equal(rows[0].title, "Completed")
  assert.equal(rows[1].title, "Your Name")
  assert.equal(rows[1].done, true)
  assert.deepEqual(plain(P.filteredList([], P.keywords("movie")).map(r => r.title)), ["Movie"])
})

test("volumes: leading read volumes fold into one row; the rest are blocks of 3-column chapters", () => {
  const L = P.mangaLayout(json("contents-manga-long.json"), false)
  assert.deepEqual(plain(L.blocks.map(b => b.type + ":" + b.label)),
                   ["folded:Volumes 1–2", "volume:Volume 3", "volume:Volume 4", "volume:Chapters"])
  const f = L.blocks[0]
  assert.equal(f.note, "2 volumes read · 6 chapters")
  assert.deepEqual(plain(f.covers), ["/vol/1.webp", "/vol/2.webp"])
  const v3 = L.blocks[1]
  assert.equal(v3.note, "Chapters 7–10 · 2 of 4 read")
  assert.equal(v3.cover, "/vol/3.webp")
  assert.equal(v3.cells.length, 4)
  const c = L.cells[v3.cells[2]]
  assert.equal(c.label, "Chapter 9")
  assert.equal(c.note, "Page 6 of 20")
  assert.equal(c.state, "in_progress")
  assert.equal(c.row, 0)
  assert.equal(c.col, 2)
  assert.equal(L.cells[v3.cells[3]].row, 1)
  assert.equal(L.cells[v3.cells[0]].done, true)
  assert.equal(L.cells[v3.cells[0]].note, "20 pages")
  // the folded row is one cell; unfolding shows every volume
  assert.equal(L.cells[f.cells[0]].folded, true)
  const U = P.mangaLayout(json("contents-manga-long.json"), true)
  assert.deepEqual(plain(U.blocks.map(b => b.label)), ["Volume 1", "Volume 2", "Volume 3", "Volume 4", "Chapters"])
})

test("volumes: one read volume isn't folded; the start is the chapter you're on", () => {
  const L = P.mangaLayout(json("contents-manga.json"), false)
  assert.deepEqual(plain(L.blocks.map(b => b.label)), ["Vol. 1", "Vol. 2", "Chapters"])
  assert.equal(L.cells[P.gridStart(L)].label, "Ch. 5")
  const long = P.mangaLayout(json("contents-manga-long.json"), false)
  assert.equal(long.cells[P.gridStart(long)].label, "Chapter 9")
})

test("volumes: arrows move by chapter and by row, across volumes", () => {
  const L = P.mangaLayout(json("contents-manga-long.json"), false)
  const at = label => L.cells.findIndex(c => c.label === label)
  const lab = i => i < 0 ? i : L.cells[i].label
  assert.equal(lab(P.gridMove(L, at("Chapter 7"), "right")), "Chapter 8")
  assert.equal(lab(P.gridMove(L, at("Chapter 9"), "down")), "Chapter 10")     // a short row: the column is clamped
  assert.equal(lab(P.gridMove(L, at("Chapter 10"), "down")), "Chapter 11")    // into the next volume
  assert.equal(lab(P.gridMove(L, at("Chapter 10"), "up")), "Chapter 7")
  assert.equal(L.cells[P.gridMove(L, at("Chapter 7"), "up")].folded, true)   // up into the folded row
  assert.equal(P.gridMove(L, 0, "left"), -1)                                  // leaving the grid
  assert.equal(P.gridMove(L, 0, "up"), 0)
  const last = L.cells.length - 1
  assert.equal(P.gridMove(L, last, "down"), last)
})

test("seasons: a bar of seasons, the one you're in picked first", () => {
  const c = json("contents-anime.json")
  assert.deepEqual(plain(P.seasonTabs(c).map(s => [s.key, s.label, s.done])), [["s1", "Season 1", true], ["s2", "Season 2", false], ["extras", "Extras", false]])
  assert.equal(P.defaultSeason(c), "s2")
  assert.equal(P.defaultSeason({ v: 1, seasons: [] }), "")
})

test("seasons: episodes with thumbnails, the one you're on marked", () => {
  const rows = P.episodeRows(json("contents-anime.json"), "s2")
  assert.deepEqual(plain(rows.map(r => r.label)), ["Episode 1", "Episode 3", "Episode 4"])
  assert.equal(rows[0].thumb, "/thumbs/201.webp")
  assert.equal(rows[0].done, true)
  assert.equal(rows[1].note, "12:40 left")
  assert.equal(rows[1].current, true)
  assert.ok(Math.abs(rows[1].progress - 680 / 1440) < 1e-9)
  assert.equal(rows[0].progress, 0)
  assert.equal(rows[2].thumb, "")
  assert.equal(rows[2].note, "Missing")
  assert.equal(P.episodeStart(rows), 1)
  assert.equal(P.episodeRows(json("contents-anime.json"), "extras")[0].label, "OP")
  assert.equal(P.episodeStart([]), -1)
})
