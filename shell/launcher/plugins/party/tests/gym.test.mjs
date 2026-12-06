// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import { load, plain } from "../../../tests/load.mjs"

const G = load(new URL("../gym.js", import.meta.url).pathname)
const P = load(new URL("../party.js", import.meta.url).pathname)
const R = load(new URL("../routes.js", import.meta.url).pathname)
const DEX = JSON.parse(fs.readFileSync(new URL("./fixtures/dex.json", import.meta.url), "utf8"))
const T0 = Date.UTC(2026, 11, 6, 12, 0, 0)
const MIN = 60000, HOUR = 60 * MIN

function game(level, patch = {}) {
  const s = plain(P.newGame("2026-12-06", 0, 161, { shiny: false, nature: "Hardy" }, DEX, T0, 9).state)
  s.team[0].level = level
  return Object.assign(s, patch)
}
const fight = (s, route, now, dex = DEX) => plain(G.battle(s, route, now, dex))

// the first minute from T0 whose battle ends the way we want
function minuteWhere(s, route, type) {
  for (let i = 0; i < 2000; i++) {
    const r = fight(s, route, T0 + i * MIN)
    if (r.events && r.events[0].type === type) return { now: T0 + i * MIN, r }
  }
  throw new Error("no " + type)
}

test("gymTeam: three of the route's first type at hi, hi + 2, hi + 4, always the same", () => {
  const t = plain(G.gymTeam(DEX, "meadow"))
  assert.deepEqual(plain(G.gymTeam(DEX, "meadow")), t)
  assert.deepEqual(t.map(m => m.level), [8, 10, 12])
  assert.deepEqual(t.map(m => m.species).sort((a, b) => a - b), [133, 161, 163])   // the normal types of meadow's pool
  for (const m of t) assert.ok(DEX[m.species].types.includes("normal"))
  const lake = plain(G.gymTeam(DEX, "lake"))
  assert.deepEqual(lake.map(m => m.level), [24, 26, 28])
  for (const m of lake) assert.ok([129, 130].includes(m.species))                     // fewer than three: repeats
  assert.deepEqual(plain(G.gymTeam(DEX, "nowhere")), [])
})

test("a strong team wins the badge, which opens the next route", () => {
  const s = game(60)
  const r = fight(s, "meadow", T0)
  assert.equal(r.events.length, 1)
  const e = r.events[0]
  assert.equal(e.type, "badge")
  assert.equal(e.route, "meadow")
  assert.equal(e.rounds.length, 3)
  assert.ok(e.rounds.filter(x => x.won).length >= 2)
  assert.deepEqual(r.state.badges, ["meadow"])
  assert.deepEqual(r.state.journal.at(-1), e)
  assert.deepEqual(plain(R.unlocked(r.state)).map(x => x.id), ["meadow", "woods"])
  assert.deepEqual(s.badges, [])                  // input untouched
})

test("the same minute replays the same battle", () => {
  const s = game(9)
  const outcome = now => { const e = fight(s, "meadow", now).events[0]; return [e.type, e.rounds] }
  const seen = new Set()
  for (let i = 0; i < 20; i++) {
    assert.deepEqual(outcome(T0 + i * MIN + 5000), outcome(T0 + i * MIN + 59000))
    seen.add(JSON.stringify(outcome(T0 + i * MIN)))
  }
  assert.ok(seen.size > 1)                        // other minutes, other dice
})

test("rounds use the best unused member", () => {
  const s = game(10)
  s.team.push(Object.assign({}, s.team[0], { uid: 2, level: 30 }), Object.assign({}, s.team[0], { uid: 3, level: 20 }))
  const rounds = fight(s, "meadow", T0).events[0].rounds
  assert.deepEqual(rounds.map(x => x.uid), [2, 3, 1])
  assert.deepEqual(rounds.map(x => x.power), [30, 20, 10])
  const solo = fight(game(10), "meadow", T0).events[0].rounds
  assert.deepEqual(solo.map(x => x.uid), [1, 1, 1])
})

test("a loss closes the gym for an hour", () => {
  const s = game(3)
  const { now, r } = minuteWhere(s, "meadow", "gymLost")
  assert.equal(r.state.gymLock.meadow, now + HOUR)
  assert.equal(r.events[0].until, now + HOUR)
  assert.ok(r.events[0].rounds.filter(x => x.won).length <= 1)
  assert.deepEqual(r.state.badges, [])
  const again = fight(r.state, "meadow", now + 30 * MIN)
  assert.ok(again.error)
  assert.equal(again.until, now + HOUR)
  assert.ok(fight(r.state, "meadow", now + HOUR).events)
})

test("a held badge can't be fought for again; a locked route's gym is refused", () => {
  const won = fight(game(60), "meadow", T0).state
  assert.match(fight(won, "meadow", T0 + HOUR).error, /Meadow Badge/)
  assert.match(fight(game(60), "woods", T0).error, /needs 1 badge/)
  assert.match(fight(game(60), "cave", T0).error, /needs 2 badges/)
  assert.ok(fight(won, "woods", T0).events)
  assert.ok(fight(game(60), "nowhere", T0).error)
})
