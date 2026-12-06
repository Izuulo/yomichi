// node --test shell/launcher/plugins/tankobon/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import { load, plain } from "../../../tests/load.mjs"

const T = load(new URL("../tankobon.js", import.meta.url).pathname)
const fixture = name => fs.readFileSync(new URL(`fixtures/${name}`, import.meta.url), "utf8")

test("mode: the bare prefix lists Continue, > lists commands, mal searches MyAnimeList", () => {
  assert.deepEqual(plain(T.mode("", true)), { mode: "continue", text: "" })
  assert.deepEqual(plain(T.mode(">", true)), { mode: "commands", text: "" })
  assert.deepEqual(plain(T.mode("> sync", true)), { mode: "commands", text: "sync" })
  assert.deepEqual(plain(T.mode("mal frieren", true)), { mode: "mal", kind: "anime", text: "frieren" })
  assert.deepEqual(plain(T.mode("m frieren", true)), { mode: "mal", kind: "anime", text: "frieren" })
  assert.deepEqual(plain(T.mode("mal manga berserk", true)), { mode: "mal", kind: "manga", text: "berserk" })
  assert.deepEqual(plain(T.mode("mal", true)), { mode: "mal", kind: "anime", text: "" })
  assert.deepEqual(plain(T.mode("frieren s2e3", true)), { mode: "search", text: "frieren s2e3", limit: 8 })
  // "malevolent" is a title, not the mal mode
  assert.deepEqual(plain(T.mode("malevolent", true)), { mode: "search", text: "malevolent", limit: 8 })
})

test("mode: without the prefix only library search, from 3 characters", () => {
  assert.deepEqual(plain(T.mode("fr", false)), { mode: "none" })
  assert.deepEqual(plain(T.mode("fri", false)), { mode: "search", text: "fri", limit: 3 })
  assert.deepEqual(plain(T.mode("mal frieren", false)), { mode: "search", text: "mal frieren", limit: 3 })
  assert.deepEqual(plain(T.mode("> sync", false)), { mode: "none" })
})

test("argv builds the tankobon-query call", () => {
  assert.deepEqual(plain(T.argv("/b/tq", { mode: "search", text: "frieren", limit: 3 })), ["/b/tq", "search", "frieren", "--limit", "3"])
  assert.deepEqual(plain(T.argv("/b/tq", { mode: "continue" })), ["/b/tq", "continue", "--limit", "6"])
  assert.deepEqual(plain(T.argv("/b/tq", { mode: "mal", kind: "manga", text: "berserk" })), ["/b/tq", "mal", "manga", "berserk", "--limit", "8"])
  assert.equal(T.argv("/b/tq", { mode: "commands", text: "" }), null)
  assert.equal(T.argv("/b/tq", { mode: "mal", kind: "anime", text: "" }), null)
})

test("parse: JSON, an error object, or a missing tool", () => {
  assert.equal(T.parse('{"v":1,"items":[]}').items.length, 0)
  assert.deepEqual(plain(T.parse('{"v":1,"error":{"kind":"offline","message":"No network"}}')),
                   { error: { kind: "offline", message: "No network" } })
  assert.equal(T.parse("").error.kind, "missing")
  assert.equal(T.parse("sh: tankobon-query: not found").error.kind, "missing")
  assert.equal(T.parse('{"v":2,"items":[]}').error.kind, "version")
})

test("pageRoute: manga and novels open as series", () => {
  assert.equal(T.pageRoute({ kind: "anime", id: -42 }), "tankobon://anime/-42")
  assert.equal(T.pageRoute({ kind: "manga", id: 7 }), "tankobon://series/7")
  assert.equal(T.pageRoute({ kind: "novel", id: 9 }), "tankobon://series/9")
})

test("searchRows (prefixed): the exact episode first, then shows, then Search MyAnimeList", () => {
  const rows = T.searchRows(T.parse(fixture("search.json")), "frieren s2e3", true)
  assert.equal(rows[0].title, "Play S2 E3 · The Land Where Souls Rest")
  assert.equal(rows[0].route, "tankobon://watch/1234")
  assert.equal(rows[0].ctrlRoute, "tankobon://anime/-42")
  assert.ok(!rows[0].noTop)
  const show = rows.find(r => r.id === "tankobon:anime:-42")
  assert.equal(show.route, "tankobon://anime/-42")
  assert.equal(show.ctrlRoute, "tankobon://resume/anime/-42")
  assert.equal(show.icon, "/home/u/.local/share/dev.tankobon.app/thumbs/ab.webp")
  assert.equal(show.subtitle, "On server · Anime · Next: S2 E3 · 12:40 left")
  assert.ok(rows[0].score > show.score)
  const mal = rows[rows.length - 1]
  assert.equal(mal.route, "tankobon://mal/search?kind=anime&q=frieren")
  assert.ok(mal.noTop)
})

test("searchRows (plain): at most 3 shows, never the Top Hit, weak matches dropped, no MAL row", () => {
  const rows = T.searchRows(T.parse(fixture("search.json")), "frieren", false)
  assert.ok(rows.length <= 3)
  assert.ok(rows.every(r => r.noTop))
  assert.ok(rows.every(r => r.score >= 0.5))
  assert.ok(!rows.some(r => r.route.indexOf("mal/search") >= 0))
  assert.ok(!rows.some(r => r.title === "Nothing Alike"))
  // the exact episode sits above every show it belongs with
  const target = rows.find(r => r.id.indexOf("tankobon:target:") === 0)
  assert.ok(rows.every(r => r === target || r.score < target.score))
})

test("searchRows: a show without next resumes to its page; manga says Manga", () => {
  const rows = T.searchRows(T.parse(fixture("search.json")), "frieren", true)
  const manga = rows.find(r => r.id === "tankobon:manga:7")
  assert.equal(manga.ctrlRoute, "tankobon://series/7")
  assert.equal(manga.subtitle, "Manga · 3 / 10")
})

test("continueRows: watching then reading, Enter resumes", () => {
  const rows = T.continueRows(T.parse(fixture("continue.json")))
  assert.deepEqual(plain(rows.map(r => r.id)), ["tankobon:anime:-42", "tankobon:manga:7"])
  assert.equal(rows[0].route, "tankobon://resume/anime/-42")
  assert.equal(rows[0].ctrlRoute, "tankobon://anime/-42")
  assert.equal(rows[0].subtitle, "On server · Continue watching · S2 E3 · 12:40 left")
  assert.equal(rows[1].subtitle, "Continue reading · Ch. 27 · p. 14")
  assert.ok(rows[0].score > rows[1].score)
})

test("malRows: Enter opens the MAL page in Tankobon, Ctrl+Enter on myanimelist.net", () => {
  const rows = T.malRows(T.parse(fixture("mal.json")), "anime")
  assert.equal(rows[0].route, "tankobon://mal/anime/52991")
  assert.equal(rows[0].url, "https://myanimelist.net/anime/52991")
  assert.equal(rows[0].subtitle, "TV · 2023 · ★ 9.3 · In library")
  assert.equal(rows[1].subtitle, "Movie · 2024 · Offline")
  assert.equal(rows[1].icon, "")
})

test("malType: the API's media_type reads like a label", () => {
  assert.equal(T.malType("tv"), "TV")
  assert.equal(T.malType("light_novel"), "Light novel")
  assert.equal(T.malType("one_shot"), "One-shot")
  assert.equal(T.malType("Movie"), "Movie")
  assert.equal(T.malType("something_new"), "Something new")
  assert.equal(T.malType(null), "")
})

test("commandRows: matches by name or word, a bare > lists them all in order", () => {
  const all = T.commandRows("")
  assert.equal(all[0].title, "Sync now")
  assert.ok(all.length > 10)
  const sync = T.commandRows("sync")
  assert.equal(sync[0].route, "tankobon://run/sync-now")
  const od = T.commandRows("online")
  assert.equal(od[0].route, "tankobon://go/settings/online-details")
  assert.deepEqual(plain(T.commandRows("zzzz")), [])
})

test("errorRows: shown only with the prefix", () => {
  const missing = T.errorRows({ error: { kind: "missing", message: "" } }, true)
  assert.match(missing[0].title, /tankobon-query/)
  assert.ok(missing[0].keepOpen)
  assert.deepEqual(plain(T.errorRows({ error: { kind: "offline", message: "No network" } }, false)), [])
  assert.equal(T.errorRows({ error: { kind: "weird", message: "Something odd" } }, true)[0].title, "Something odd")
})

test("nameOnly strips an episode, chapter or volume suffix for scoring", () => {
  assert.equal(T.nameOnly("frieren s2e3"), "frieren")
  assert.equal(T.nameOnly("frieren season 2 ep 3"), "frieren")
  assert.equal(T.nameOnly("berserk ch 27"), "berserk")
  assert.equal(T.nameOnly("berserk vol. 3"), "berserk")
  assert.equal(T.nameOnly("frieren 5"), "frieren")
  assert.equal(T.nameOnly("86"), "86")
})
