// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import { load, plain } from "../../../tests/load.mjs"

const P = load(new URL("../party.js", import.meta.url).pathname)

test("contributionQuery asks one collection per year at most", () => {
  const one = P.contributionQuery("2026-12-05", "2026-12-07")
  assert.match(one, /c0: contributionsCollection\(from: "2026-12-05T00:00:00Z", to: "2026-12-07T23:59:59Z"\)/)
  assert.doesNotMatch(one, /c1:/)
  const two = P.contributionQuery("2025-01-01", "2026-03-01")
  assert.match(two, /c0: contributionsCollection\(from: "2025-01-01T00:00:00Z", to: "2025-12-31T23:59:59Z"\)/)
  assert.match(two, /c1: contributionsCollection\(from: "2026-01-01T00:00:00Z", to: "2026-03-01T23:59:59Z"\)/)
  assert.match(two, /contributionDays \{ date contributionCount \}/)
})

test("parseCalendar merges the collections into { date: count }", () => {
  const json = JSON.stringify({ data: { viewer: {
    c0: { contributionCalendar: { weeks: [{ contributionDays: [{ date: "2026-12-05", contributionCount: 3 }] }] } },
    c1: { contributionCalendar: { weeks: [{ contributionDays: [{ date: "2026-12-06", contributionCount: 0 },
                                                                { date: "2026-12-07", contributionCount: 9 }] }] } },
  } } })
  assert.deepEqual(plain(P.parseCalendar(json)), { "2026-12-05": 3, "2026-12-06": 0, "2026-12-07": 9 })
})

test("parseCalendar rejects errors and junk", () => {
  assert.equal(P.parseCalendar("not json"), null)
  assert.equal(P.parseCalendar(JSON.stringify({ errors: [{ message: "Bad credentials" }] })), null)
  assert.equal(P.parseCalendar(JSON.stringify({ data: { viewer: {} } })), null)
})

const GOOD = { version: 1, start: "2026-12-05", baseline: 3, xpHanded: 10, contributions: 4, expShare: false, nextUid: 2,
  lastSync: "", lastError: "", team: [{ uid: 1, species: 25, nickname: "", level: 5, xp: 10, shiny: false,
  nature: "Jolly", joined: "2026-12-05", waiting: false }], box: [], owned: [25] }

test("fromText: empty is a new player, a good (v1) save loads", () => {
  assert.deepEqual(plain(P.fromText("")), { status: "empty", state: null, migrated: false })
  const r = P.fromText(JSON.stringify(GOOD), "2026-12-05", 1000, 1)
  assert.equal(r.status, "ok")
  const s = plain(r.state)
  for (const k of ["start", "baseline", "xpHanded", "contributions", "expShare", "nextUid"])
    assert.deepEqual(s[k], GOOD[k], k)
  const { ivs, evs, ...core } = s.team[0]
  assert.deepEqual([core], GOOD.team)
  assert.equal(s.box, undefined)
  assert.deepEqual(P.members(s).map(m => m.uid), [1])
  assert.deepEqual(s.caught, [25])
})

test("fromText fills missing optional fields", () => {
  const raw = JSON.parse(JSON.stringify(GOOD))
  delete raw.expShare; delete raw.lastError; delete raw.box; delete raw.team[0].nickname; delete raw.team[0].waiting
  delete raw.owned
  const r = P.fromText(JSON.stringify(raw))
  assert.equal(r.status, "ok")
  assert.equal(r.state.expShare, false)
  assert.equal(P.members(r.state).length, 1)
  assert.equal(r.state.team[0].nickname, "")
  assert.equal(r.state.team[0].waiting, false)
  assert.deepEqual(plain(r.state.caught), [25])
})

test("fromText: broken saves are broken, newer ones read-only", () => {
  assert.equal(P.fromText("{").status, "broken")
  assert.equal(P.fromText("[]").status, "broken")
  assert.equal(P.fromText(JSON.stringify({ ...GOOD, start: "yesterday" })).status, "broken")
  assert.equal(P.fromText(JSON.stringify({ ...GOOD, team: [] })).status, "broken")
  assert.equal(P.fromText(JSON.stringify({ ...GOOD, team: [{ uid: 1 }] })).status, "broken")
  const newer = P.fromText(JSON.stringify({ ...GOOD, version: 5 }))
  assert.equal(newer.status, "newer")
  assert.equal(newer.state.team.length, 1)
})

test("fromText clamps a start date in the future to today", () => {
  const r = P.fromText(JSON.stringify({ ...GOOD, start: "2027-01-01" }), "2026-12-05")
  assert.equal(r.state.start, "2026-12-05")
})
