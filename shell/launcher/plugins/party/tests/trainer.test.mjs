// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import { load } from "../../../tests/load.mjs"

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
