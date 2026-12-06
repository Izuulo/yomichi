// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import { load, plain } from "../../../tests/load.mjs"

const R = load(new URL("../routes.js", import.meta.url).pathname)
const DEX = JSON.parse(fs.readFileSync(new URL("./fixtures/dex.json", import.meta.url), "utf8"))
const ids = (routeId, dex = DEX) => plain(R.pool(dex, routeId)).map(p => p.id)

test("eight routes in order with the spec's levels and badges", () => {
  assert.deepEqual(plain(R.ROUTES).map(r => r.id), ["meadow", "woods", "cave", "lake", "power", "volcano", "tower", "summit"])
  assert.deepEqual(plain(R.ROUTES).map(r => [r.lo, r.hi, r.badges]),
    [[3, 8, 0], [6, 12, 1], [10, 18, 2], [15, 24, 3], [20, 30, 4], [26, 36, 5], [32, 44, 6], [40, 55, 7]])
  assert.deepEqual(plain(R.route("tower").types), ["ghost", "psychic", "dark", "fairy"])
  assert.equal(R.route("nowhere"), null)
})

test("the type chart covers 18 types; known matchups", () => {
  assert.equal(R.TYPES.length, 18)
  for (const a of Object.keys(R.CHART)) {
    assert.ok(R.TYPES.includes(a), a)
    for (const d of Object.keys(R.CHART[a])) assert.ok(R.TYPES.includes(d), a + " -> " + d)
  }
  assert.equal(R.typeMult(["water"], ["fire"]), 2)
  assert.equal(R.typeMult(["fire"], ["water", "rock"]), 0.25)
  assert.equal(R.typeMult(["normal"], ["ghost"]), 0)
  assert.equal(R.typeMult(["electric"], ["water", "flying"]), 4)
  assert.equal(R.typeMult(["ground"], ["flying"]), 0)
  assert.equal(R.typeMult(["dragon"], ["fairy"]), 0)
  assert.equal(R.typeMult(["psychic"], ["dark"]), 0)
  assert.equal(R.typeMult(["fighting"], ["normal"]), 2)
  assert.equal(R.typeMult(["normal"], ["normal"]), 1)
})

test("typeMult takes the best of two attacking types", () => {
  assert.equal(R.typeMult(["grass", "poison"], ["water"]), 2)
  assert.equal(R.typeMult(["normal", "fighting"], ["ghost"]), 0)
  assert.equal(R.typeMult(["normal", "ghost"], ["ghost"]), 2)
  assert.equal(R.typeMult([], ["fire"]), 1)
})

test("unlocked goes by the number of badges", () => {
  assert.deepEqual(plain(R.unlocked({ badges: [] })).map(r => r.id), ["meadow"])
  assert.deepEqual(plain(R.unlocked({ badges: ["meadow", "woods"] })).map(r => r.id), ["meadow", "woods", "cave"])
  assert.equal(R.unlocked({ badges: R.ROUTES.map(r => r.id) }).length, 8)
  assert.deepEqual(plain(R.unlocked({})).map(r => r.id), ["meadow"])
})

test("evolveLevel: 0 for a base form, else the level from the previous stage", () => {
  assert.equal(R.evolveLevel(DEX, 1), 0)
  assert.equal(R.evolveLevel(DEX, 2), 16)
  assert.equal(R.evolveLevel(DEX, 3), 32)
  assert.equal(R.evolveLevel(DEX, 149), 55)
  assert.equal(R.evolveLevel(DEX, 9999), 0)
})

test("meadow's pool: base forms of its types, no legendaries, no late evolutions", () => {
  const m = ids("meadow")
  for (const id of [1, 133, 161, 163, 165]) assert.ok(m.includes(id), "has " + id)
  for (const id of [2, 3, 150, 151, 162, 164, 166, 25]) assert.ok(!m.includes(id), "not " + id)
})

test("an evolved form joins a pool only when it evolves by the route's top level", () => {
  assert.ok(!ids("woods").includes(2))           // Ivysaur evolves at 16, Woods tops out at 12
  assert.ok(ids("lake").includes(130))           // Gyarados at 20, Lake hi 24
  assert.ok(ids("tower").includes(93))           // Haunter at 25
  assert.ok(ids("summit").includes(164))         // Noctowl at 20, flying
  assert.ok(ids("summit").includes(148))         // Dragonair at 30
  assert.ok(ids("summit").includes(149))         // Dragonite at 55 = hi
  assert.ok(ids("volcano").includes(59))         // Arcanine at 36 = hi
  assert.ok(!ids("tower").includes(150))         // Mewtwo is legendary
  assert.ok(!ids("tower").includes(151))         // Mew is mythical
})

test("weights are capture rates, 45 when missing; unknown route is empty", () => {
  const p = plain(R.pool(DEX, "lake"))
  assert.deepEqual(p, [{ id: 129, weight: 255 }, { id: 130, weight: 45 }])
  const dex = JSON.parse(JSON.stringify(DEX))
  delete dex[129].captureRate
  assert.equal(plain(R.pool(dex, "lake"))[0].weight, 45)
  assert.deepEqual(plain(R.pool(DEX, "nowhere")), [])
})

test("legendaryPool lists legendary and mythical species", () => {
  assert.deepEqual(plain(R.legendaryPool(DEX)), [150, 151])
})
