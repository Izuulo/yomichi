// node --test shell/launcher/plugins/tankobon/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import { load, plain } from "../../../tests/load.mjs"

const P = load(new URL("../panel.js", import.meta.url).pathname)
const json = name => JSON.parse(fs.readFileSync(new URL(`fixtures/${name}`, import.meta.url), "utf8"))

test("tabs: each tab's tankobon-query calls", () => {
  assert.deepEqual(plain(P.tabCalls("/b/tq", "continue")), [["/b/tq", "continue", "--limit", "30"]])
  assert.deepEqual(plain(P.tabCalls("/b/tq", "anime")), [["/b/tq", "library", "anime", "--sort", "activity", "--limit", "300"]])
  assert.deepEqual(plain(P.tabCalls("/b/tq", "manga")), [["/b/tq", "library", "manga", "--sort", "activity", "--limit", "300"]])
  assert.deepEqual(plain(P.tabCalls("/b/tq", "recent")), [["/b/tq", "library", "anime", "--sort", "recent", "--limit", "30"],
                                                         ["/b/tq", "library", "manga", "--sort", "recent", "--limit", "30"]])
  assert.deepEqual(plain(P.tabCalls("/b/tq", "calendar")), [["/b/tq", "calendar", "--days", "7"]])
})

test("list: library items become shows, newest first on Recent", () => {
  const rows = P.listRows("recent", [json("library-anime.json"), json("library-manga.json")], 0)
  assert.deepEqual(plain(rows.map(r => r.title)), ["Frieren Specials", "Berserk", "Frieren: Beyond Journey's End"])
  assert.equal(rows[1].kind, "manga")
  assert.equal(rows[1].detailKind, "series")
  assert.equal(rows[1].note, "Ch. 27 · p. 14")
  assert.equal(rows[0].note, "0 / 4")
})

test("list: Continue puts watching before reading", () => {
  const rows = P.listRows("continue", [json("continue.json")], 0)
  assert.deepEqual(plain(rows.map(r => [r.title, r.note])), [["Frieren: Beyond Journey's End", "S2 E3 · 12:40 left"], ["Berserk", "Ch. 27 · p. 14"]])
  assert.equal(rows[0].selectable, true)
})

test("list: the calendar groups by day under headers that aren't selectable", () => {
  const now = Date.UTC(2026, 11, 6, 12) / 1000
  const rows = P.listRows("calendar", [json("calendar.json")], now)
  assert.deepEqual(plain(rows.map(r => r.header ? "# " + r.title : r.title)), ["# Today", "Frieren: Beyond Journey's End", "# Tue 8 Dec", "Dandadan"])
  assert.equal(rows[0].selectable, false)
  assert.match(rows[1].note, /^E13 · \d\d:\d\d · auto-get$/)
  assert.match(rows[3].note, /^E5 · \d\d:\d\d$/)
})

test("list: an error answer gives no rows", () => {
  assert.deepEqual(plain(P.listRows("anime", [{ error: { kind: "missing" } }], 0)), [])
})

test("tree: anime seasons fold, the season with the next episode starts open", () => {
  const c = json("contents-anime.json")
  const open = P.defaultOpen(c)
  assert.deepEqual(plain(open), { "s2": true })
  const rows = P.treeRows(c, open)
  assert.deepEqual(plain(rows.map(r => (r.group ? "▸ " : "  ") + r.label)), ["▸ Season 1", "▸ Season 2", "  E1", "  E3", "  E4", "▸ Extras"])
  assert.equal(rows[0].note, "2 / 2")
  assert.equal(rows[0].open, false)
  assert.equal(rows[1].open, true)
  assert.equal(rows[3].title, "The Land Where Souls Rest")
  assert.equal(rows[3].note, "12:40 left · server")
  assert.equal(rows[3].state, "in_progress")
  assert.equal(rows[3].route, "tankobon://watch/203")
  assert.equal(rows[4].note, "missing")
  assert.equal(rows[2].note, "24:00 · server")
})

test("tree: manga volumes hold chapters; the volume row reads its first unread chapter", () => {
  const c = json("contents-manga.json")
  const open = P.defaultOpen(c)
  assert.deepEqual(plain(open), { "v2": true })
  const rows = P.treeRows(c, open)
  assert.deepEqual(plain(rows.map(r => (r.group ? "▸ " : "  ") + r.label)), ["▸ Vol. 1", "▸ Vol. 2", "  Ch. 4", "  Ch. 5", "▸ Chapters"])
  assert.equal(rows[1].route, "tankobon://read/15")
  assert.equal(rows[1].note, "1 / 2")
  assert.equal(rows[3].note, "p. 14 / 32 · server")
  const all = P.treeRows(c, P.toggle(open, "loose"))
  assert.equal(all[all.length - 1].label, "Ch. 27.5")
})

test("tree: a show with one group starts open; toggle flips one key", () => {
  const c = { v: 1, seasons: [{ season: 1, label: "Season 1", episodes: [] }], extras: [] }
  assert.deepEqual(plain(P.defaultOpen(c)), { "s1": true })
  assert.deepEqual(plain(P.toggle({ s1: true }, "s1")), {})
  assert.deepEqual(plain(P.toggle({}, "s1")), { s1: true })
})

test("actions: what the show's chips do", () => {
  const d = json("detail-anime.json").item
  const a = P.actions({ kind: "anime", id: -42 }, d)
  assert.deepEqual(plain(a.map(x => x.title)), ["Play S2 E3 · 12:40 left", "Show page", "Get…", "Folder", "MyAnimeList"])
  assert.equal(a[0].route, "tankobon://resume/anime/-42")
  assert.equal(a[1].route, "tankobon://anime/-42")
  assert.equal(a[2].route, "tankobon://get/anime/-42")
  assert.equal(a[3].path, "/home/u/Videos/Frieren")
  assert.equal(a[4].url, "https://myanimelist.net/anime/52991")
  const m = P.actions({ kind: "manga", id: 7 }, { next: null, malId: 2, folders: [{ name: "Server", path: "/srv/x", here: false }] })
  assert.deepEqual(plain(m.map(x => x.title)), ["Show page", "Get…", "Server folder", "MyAnimeList"])
  assert.equal(m[0].route, "tankobon://series/7")
  assert.equal(m[2].route, "tankobon://go/server")
  assert.equal(m[3].url, "https://myanimelist.net/manga/2")
})

test("facts: the hero's one line of facts", () => {
  const d = json("detail-anime.json").item
  const now = 1796600000 - 2 * 86400 - 60
  assert.equal(P.facts(d, now), "★ 9.30 · watching · your 10 · E13 in 2 days")
  assert.equal(P.facts({}, now), "")
})

test("hero: backdrop, then banner, then the cover", () => {
  assert.equal(P.heroArt({ backdrop: "/b.webp", banner: "/a.webp", cover: "/c.webp" }), "file:///b.webp")
  assert.equal(P.heroArt({ backdrop: null, banner: "/a.webp" }), "file:///a.webp")
  assert.equal(P.heroArt({ coverLarge: "/l.webp", cover: "/c.webp" }), "file:///l.webp")
  assert.equal(P.heroArt(null), "")
})

test("arg: the face's arg names a show", () => {
  assert.deepEqual(plain(P.parseArg("anime:-42")), { kind: "anime", id: -42 })
  assert.deepEqual(plain(P.parseArg("manga:7")), { kind: "manga", id: 7 })
  assert.deepEqual(plain(P.parseArg("calendar")), { tab: "calendar" })
  assert.equal(P.parseArg("anime:x"), null)
  assert.equal(P.parseArg(""), null)
})

test("step: moving skips headers and wraps", () => {
  const rows = [{ selectable: false }, { selectable: true }, { selectable: false }, { selectable: true }]
  assert.equal(P.step(rows, 1, 1), 3)
  assert.equal(P.step(rows, 3, 1), 1)
  assert.equal(P.step(rows, 1, -1), 3)
  assert.equal(P.step(rows, -1, 1), 1)
  assert.equal(P.step([], 0, 1), -1)
})

test("search: sections for a target, library, commands and MyAnimeList", () => {
  const rows = P.searchList("frieren s2e3", json("search.json"), json("mal.json"), "anime")
  const heads = rows.filter(r => r.header).map(r => r.title)
  assert.deepEqual(plain(heads), ["Go to", "Library", "MyAnimeList"])
  assert.equal(rows[1].route, "tankobon://watch/1234")
  assert.deepEqual(plain(rows[1].show), { kind: "anime", id: -42 })
  assert.equal(rows[3].key, "anime:-42")
  const mal = rows.slice(rows.findIndex(r => r.title === "MyAnimeList") + 1)
  assert.equal(mal[0].route, "tankobon://mal/anime/52991")
  assert.equal(mal[0].url, "https://myanimelist.net/anime/52991")
  const cmds = P.searchList("sync", { v: 1, items: [], target: null }, null)
  assert.deepEqual(plain(cmds.map(r => r.title)).slice(0, 2), ["Commands", "Sync now"])
  assert.deepEqual(plain(P.searchList("  ", null, null)), [])
})

test("search: a missing tool is one row; MyAnimeList only when the library is thin or asked", () => {
  const rows = P.searchList("zzzz", { error: { kind: "missing", message: "" } }, null)
  assert.match(rows[1].title, /tankobon-query/)
  assert.equal(P.wantsMal("mal frieren", null), true)
  assert.equal(P.wantsMal("frieren", json("search.json")), false)
  assert.equal(P.wantsMal("frieren", { v: 1, items: [] }), true)
  assert.equal(P.wantsMal("fr", { v: 1, items: [] }), false)
})
