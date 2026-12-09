import { test } from "node:test"
import assert from "node:assert/strict"
import { lib, plain } from "./load.mjs"
const C = lib("claude")

test("level: amber from 75%, red from 90%", () => {
  assert.equal(C.level(0.5), 0)
  assert.equal(C.level(0.75), 1)
  assert.equal(C.level(0.9), 2)
})

test("parse reads both windows", () => {
  const t = JSON.stringify({ rate_limits: { five_hour: { used_percentage: 17, resets_at: 100 }, seven_day: { used_percentage: 73, resets_at: 200 } } })
  assert.deepEqual(plain(C.parse(t)), { fiveHour: 0.17, fiveHourResets: 100, week: 0.73, weekResets: 200 })
})

test("parse: bad json or no rate_limits gives null", () => {
  assert.equal(C.parse("not json"), null)
  assert.equal(C.parse("{}"), null)
})

test("current: a passed reset time means 0", () => {
  assert.equal(C.current(0.8, 100, 99), 0.8)
  assert.equal(C.current(0.8, 100, 100), 0)
  assert.equal(C.current(0.8, 0, 100), 0.8)
})

test("countdown", () => {
  assert.equal(C.countdown(0, 10), "")
  assert.equal(C.countdown(10, 10), "reset")
  assert.equal(C.countdown(10 + 45 * 60, 10), "45m")
  assert.equal(C.countdown(10 + 3600 * 2 + 60 * 5, 10), "2h 5m")
  assert.equal(C.countdown(10 + 86400 * 3 + 3600 * 2, 10), "3d 2h")
})
