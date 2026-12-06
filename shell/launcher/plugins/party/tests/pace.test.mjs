// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import { load, plain } from "../../../tests/load.mjs"

const P = load(new URL("../party.js", import.meta.url).pathname)

test("effective counts 20 in full, then by square root", () => {
  assert.equal(P.effective(0), 0)
  assert.equal(P.effective(7), 7)
  assert.equal(P.effective(20), 20)
  assert.equal(P.effective(29), 23)
  assert.ok(Math.abs(P.effective(150) - 31.40) < 0.01)
  assert.equal(P.effective(-3), 0)
})

test("streak bonus is +10 % a day after the first, capped at x1.5", () => {
  assert.equal(P.streakMult(0), 1)
  assert.equal(P.streakMult(1), 1)
  assert.ok(Math.abs(P.streakMult(3) - 1.2) < 1e-9)
  assert.equal(P.streakMult(6), 1.5)
  assert.equal(P.streakMult(40), 1.5)
})

test("dayXp is 10 per effective contribution times the streak", () => {
  assert.equal(P.dayXp(0, 5), 0)
  assert.equal(P.dayXp(10, 1), 100)
  assert.equal(P.dayXp(10, 6), 150)
})

test("addDays and dayRange walk calendar dates", () => {
  assert.equal(P.addDays("2026-12-31", 1), "2027-01-01")
  assert.equal(P.addDays("2024-03-01", -1), "2024-02-29")
  assert.deepEqual(plain(P.dayRange("2026-12-30", "2027-01-02")), ["2026-12-30", "2026-12-31", "2027-01-01", "2027-01-02"])
  assert.deepEqual(plain(P.dayRange("2026-12-05", "2026-12-04")), [])
})

test("earned skips the baseline, builds streaks, and floors the XP", () => {
  const days = { "2026-12-05": 312, "2026-12-06": 10, "2026-12-07": 10, "2026-12-08": 0, "2026-12-09": 10 }
  // start day: 312 - 300 = 12 counted, streak 1 -> 120
  // 12-06: 10, streak 2 -> 110 · 12-07: 10, streak 3 -> 120 · 12-08: 0 · 12-09: streak 1 -> 100
  const e = P.earned(days, "2026-12-05", 300, "2026-12-09")
  assert.equal(e.contributions, 42)
  assert.equal(e.xp, 450)
})

test("earned never counts days after today or before the start", () => {
  const days = { "2026-12-04": 50, "2026-12-05": 5, "2026-12-06": 50 }
  assert.deepEqual(plain(P.earned(days, "2026-12-05", 0, "2026-12-05")), { xp: 50, contributions: 5 })
})

test("currentStreak ends today, or yesterday while today has none yet", () => {
  const days = { "2026-12-03": 1, "2026-12-04": 4, "2026-12-05": 0 }
  assert.equal(P.currentStreak(days, "2026-12-01", "2026-12-05"), 2)
  assert.equal(P.currentStreak({ ...days, "2026-12-05": 2 }, "2026-12-01", "2026-12-05"), 3)
  assert.equal(P.currentStreak({ "2026-12-03": 1 }, "2026-12-01", "2026-12-05"), 0)
})

test("level n -> n+1 costs 300 + 5n, 54 450 XP to level 100", () => {
  assert.equal(P.levelCost(1), 305)
  let total = 0
  for (let n = 1; n < 100; n++) total += P.levelCost(n)
  assert.equal(total, 54450)
})

test("natures: 25, speed ones learn fastest", () => {
  assert.equal(Object.keys(P.NATURES).length, 25)
  assert.equal(P.natureMultiplier("Jolly"), 1.1)
  assert.equal(P.natureMultiplier("Adamant"), 1.05)
  assert.equal(P.natureMultiplier("Bold"), 0.95)
  assert.equal(P.natureMultiplier("Hardy"), 1)
  assert.equal(P.natureMultiplier("nonsense"), 1)
})

test("badges by contributions, rank by total level", () => {
  assert.deepEqual(plain(P.badges(99)), [])
  assert.deepEqual(plain(P.badges(500)), ["Boulder", "Cascade"])
  assert.equal(P.badges(1e9).length, 8)
  assert.equal(P.rank(0), "Rookie")
  assert.equal(P.rank(60), "Trainer")
  assert.equal(P.rank(449), "Veteran")
  assert.equal(P.rank(600), "Champion")
})

test("the leader reaches level 100 in 6-9 months at my 90-day pace", () => {
  // my contribution calendar, 2026-09-07 .. 2026-12-05 (105 a day on average), repeated
  const pattern = [0,0,0,0,0,0,0,0,0,0,0,24,19,7,0,28,41,60,1,51,129,89,103,5,68,81,57,141,72,19,21,23,59,69,149,148,
    202,308,228,115,100,196,167,95,180,140,75,113,90,76,78,86,63,63,187,126,137,174,109,331,132,128,131,132,112,263,173,
    66,93,187,96,134,103,145,84,121,157,218,143,429,154,180,152,143,121,72,77,119,194,312]
  let acc = 0, level = 1, streak = 0, day = 0
  while (level < 100 && day < 1000) {
    const c = pattern[day % pattern.length]
    streak = c > 0 ? streak + 1 : 0
    acc += Math.floor(P.dayXp(c, streak) * P.PACE.leaderShare)
    while (level < 100 && acc >= P.levelCost(level)) { acc -= P.levelCost(level); level++ }
    day++
  }
  assert.ok(day >= 180 && day <= 275, `took ${day} days`)
})
