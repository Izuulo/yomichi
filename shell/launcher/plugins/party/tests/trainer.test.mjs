// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import { load, plain } from "../../../tests/load.mjs"

const T = load(new URL("../trainer.js", import.meta.url).pathname)

test("every frame is 16 x 24 and uses only palette colours", () => {
  assert.equal(T.FRAMES.length, 4)
  assert.equal(T.BOB.length, 4)
  for (const f of T.FRAMES) {
    assert.equal(f.length, T.H)
    for (const row of f) {
      assert.equal(row.length, T.W, row)
      for (const ch of row) assert.ok(ch === "." || ch in T.PALETTE, `unknown pixel ${ch}`)
    }
  }
})

test("sky by the hour, themes fall back to the meadow", () => {
  assert.deepEqual([...T.skyColors(12)], ["#4f8fdc", "#a9d4f5"])
  assert.equal(T.isNight(23), true)
  assert.equal(T.isNight(-1), true)
  assert.equal(T.isNight(10), false)
  assert.equal(T.theme("nowhere").midKind, "hills")
  assert.equal(T.theme("cave").midKind, "rocks")
})

test("a gym replay: meet, clash and result for each round, then the end card", () => {
  const rounds = [{ species: 1, gym: 4, won: true }, { species: 7, gym: 10, won: false }, { species: 25, gym: 16, won: true }]
  const steps = plain(T.replaySteps(rounds)).map(s => [s.round, s.phase])
  assert.deepEqual(steps, [
    [0, "meet"], [0, "clash"], [0, "result"],
    [1, "meet"], [1, "clash"], [1, "result"],
    [2, "meet"], [2, "clash"], [2, "result"],
    [2, "end"]
  ])
  assert.ok(T.replaySteps(rounds).every(s => s.ms > 0))
  assert.equal(T.replaySteps([]).length, 0)
  assert.equal(T.replaySteps(null).length, 0)
  // under 8 s in all: the bar is a glance
  assert.ok(T.replaySteps(rounds).reduce((a, s) => a + s.ms, 0) < 8000)
})
