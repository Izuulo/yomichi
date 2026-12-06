// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import { load, plain } from "../../../tests/load.mjs"

const P = load(new URL("../party.js", import.meta.url).pathname)
const St = load(new URL("../stats.js", import.meta.url).pathname)
const DEX = JSON.parse(fs.readFileSync(new URL("./fixtures/dex.json", import.meta.url), "utf8"))
const NOW = Date.UTC(2026, 11, 6, 12, 0, 0)

// the shape of my save on 2026-12-05
const V1 = { version: 1, start: "2026-12-05", baseline: 334, xpHanded: 10, contributions: 1, expShare: false, nextUid: 2,
  lastSync: "2026-12-06T02:38:25.554Z", lastError: "", team: [{ uid: 1, species: 147, nickname: "", level: 5, xp: 10,
  shiny: false, nature: "Quiet", joined: "2026-12-05", waiting: false }], box: [], owned: [147] }

test("a v1 save migrates to v3 without losing anything", () => {
  const r = P.fromText(JSON.stringify(V1), "2026-12-06", NOW, 42)
  assert.equal(r.status, "ok")
  assert.equal(r.migrated, true)
  const s = plain(r.state)
  assert.equal(s.version, 4)
  assert.deepEqual(s.team.map(({ ivs, evs, ...core }) => core), V1.team)
  assert.deepEqual(s.team[0].ivs, plain(St.ivs(42, 1)))
  assert.equal(s.box, undefined)
  assert.equal(s.boxes.length, 32)
  assert.equal(s.xpHanded, 10)
  assert.equal(s.contributions, 1)
  assert.equal(s.owned, undefined)
  assert.deepEqual(s.seen, [147])
  assert.deepEqual(s.caught, [147])
  assert.equal(s.wallet, 1000)
  assert.deepEqual(s.bag, { poke: 5 })
  assert.equal(s.route, "meadow")
  assert.equal(s.catchRule, "new")
  assert.equal(s.lastTick, NOW)
  assert.equal(s.seenUntil, NOW)
  assert.equal(s.seed, 42)
  assert.equal(s.moneyHanded, 100)          // old contributions don't pay
  assert.deepEqual(s.eggs, [])
  assert.deepEqual(s.journal, [])
  assert.deepEqual(s.badges, [])
  assert.deepEqual(s.gymLock, {})
  assert.deepEqual(s.recent, {})
  assert.equal(s.lureUntil, 0)
})

test("a v3 save round-trips unchanged", () => {
  const s = plain(P.fromText(JSON.stringify(V1), "2026-12-06", NOW, 42).state)
  s.wallet = 1234; s.bag = { poke: 2, great: 1 }; s.route = "woods"; s.badges = ["meadow"]
  s.eggs = [{ id: 1, species: 1, steps: 10, need: 7200 }]; s.journal = [{ t: NOW, type: "encounter", species: 1 }]
  s.gymLock = { woods: NOW + 1 }; s.recent = { "2026-12-06": 3 }; s.catchRule = "off"; s.lureUntil = NOW + 5
  const r = P.fromText(JSON.stringify(s), "2026-12-06", NOW + 999, 7)
  assert.equal(r.status, "ok")
  assert.equal(r.migrated, false)
  assert.deepEqual(plain(r.state), s)
})

test("v2 fields that are junk get their defaults; seen includes caught", () => {
  const s = plain(P.fromText(JSON.stringify(V1), "2026-12-06", NOW, 42).state)
  s.wallet = -5; s.bag = { poke: -1, great: "x", ultra: 2 }; s.route = 7; s.catchRule = "maybe"; s.seen = []
  s.journal = "no"; s.eggs = [{ junk: true }]
  const r = plain(P.fromText(JSON.stringify(s), "2026-12-06", NOW, 42).state)
  assert.equal(r.wallet, 0)
  assert.deepEqual(r.bag, { ultra: 2 })
  assert.equal(r.route, "meadow")
  assert.equal(r.catchRule, "new")
  assert.deepEqual(r.seen, [147])
  assert.deepEqual(r.journal, [])
  assert.deepEqual(r.eggs, [])
})

test("a save from v4 opens read-only", () => {
  assert.equal(P.fromText(JSON.stringify({ ...V1, version: 5 }), "2026-12-06", NOW, 1).status, "newer")
})

test("newGame is v4 with the starter seen and caught", () => {
  const s = plain(P.newGame("2026-12-06", 0, 1, { shiny: false, nature: "Hardy" }, DEX, NOW, 9).state)
  assert.equal(s.version, 4)
  assert.deepEqual(s.seen, [1])
  assert.deepEqual(s.caught, [1])
  assert.equal(s.wallet, 1000)
  assert.equal(s.lastTick, NOW)
  assert.equal(s.seed, 9)
  assert.equal(s.moneyHanded, 0)
})

test("the slot file: only 'test' means test", () => {
  assert.equal(P.parseSlot("test\n"), "test")
  for (const t of ["", "real", "TEST2", "garbage", null, undefined]) assert.equal(P.parseSlot(t), "real")
})

test("the test save's path never is the real one", () => {
  assert.equal(P.slotPath("/s/party.json", "real"), "/s/party.json")
  assert.equal(P.slotPath("/s/party.json", "test"), "/s/party-test.json")
  assert.notEqual(P.slotPath("/s/party-test.json", "test"), "/s/party-test.json")
})
