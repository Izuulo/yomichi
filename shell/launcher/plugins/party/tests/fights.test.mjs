// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import { load, plain } from "../../../tests/load.mjs"

const F = load(new URL("../fights.js", import.meta.url).pathname)
const fight = (id, t, kind = "wild") => ({ id, t, kind, route: "meadow", a: [], b: [], winner: "a", turns: [] })

test("parse: junk gives {}, bad entries are dropped", () => {
  assert.deepEqual(plain(F.parse("")), {})
  assert.deepEqual(plain(F.parse("nope")), {})
  assert.deepEqual(plain(F.parse("[1]")), {})
  const good = fight("w1", 1)
  assert.deepEqual(plain(F.parse(JSON.stringify({ w1: good, w2: { id: "w2" }, x: fight("other", 2) }))), { w1: good })
})

test("add keeps the newest 50 wild and 20 gym fights, and leaves its input alone", () => {
  let map = {}
  const list = []
  for (let i = 1; i <= 60; i++) list.push(fight("w" + i, i))
  for (let i = 1; i <= 25; i++) list.push(fight("g" + i, i, "gym"))
  map = F.add(map, list)
  const ids = Object.keys(plain(map))
  assert.equal(ids.filter(k => k[0] === "w").length, 50)
  assert.equal(ids.filter(k => k[0] === "g").length, 20)
  assert.equal(F.get(map, "w10"), null)
  assert.equal(F.get(map, "w11").t, 11)
  assert.equal(F.get(map, "g6").t, 6)
  const before = plain(map)
  const more = F.add(map, [fight("w61", 61)])
  assert.deepEqual(plain(map), before)
  assert.equal(F.get(more, "w11"), null)
  assert.equal(F.get(more, "w61").t, 61)
  assert.equal(F.get(more, "toString"), null)
})
