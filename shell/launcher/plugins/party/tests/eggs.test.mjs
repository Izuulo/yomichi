// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import { load, plain } from "../../../tests/load.mjs"

const I = load(new URL("../idle.js", import.meta.url).pathname)
const P = load(new URL("../party.js", import.meta.url).pathname)
const R = load(new URL("../routes.js", import.meta.url).pathname)
const DEX = JSON.parse(fs.readFileSync(new URL("./fixtures/dex.json", import.meta.url), "utf8"))
const T0 = Date.UTC(2026, 11, 6, 0, 0, 0)
const MIN = 60000, DAY = 24 * 60 * MIN

function game(seed = 7, patch = {}) {
  const s = plain(P.newGame("2026-12-06", 0, 1, { shiny: false, nature: "Hardy" }, DEX, T0, seed).state)
  return Object.assign(s, patch)
}
const run = (s, ms) => { const r = I.advance(s, ms, DEX, 0); return { state: plain(r.state), events: plain(r.events) } }
const of = (events, type) => events.filter(e => e.type === type)
const meadowBase = plain(R.pool(DEX, "meadow")).map(p => p.id).filter(id => !DEX[id].from)

test("eggNeed: 7200 steps for capture rate 255, up to 4× for the rarest", () => {
  assert.equal(I.eggNeed(DEX, 161), 7200)       // 255
  assert.equal(I.eggNeed(DEX, 439), 14400)      // 145
  assert.equal(I.eggNeed(DEX, 1), 28800)        // 45
  assert.equal(I.eggNeed(DEX, 150), 28800)      // 3
})

test("wins find an egg about 1 in 40; at most 3 are carried, the rest pay ₽ 500", () => {
  let s = game(11, { catchRule: "off" })
  s.team[0].level = 60
  let wins = 0, found = 0, extra = 0, events = []
  for (let d = 1; d <= 12; d++) {
    const r = run(s, T0 + d * DAY)
    s = r.state
    events = events.concat(r.events)
    assert.ok(s.eggs.length <= 3)
  }
  wins = of(events, "encounter").filter(e => e.won).length
  found = of(events, "egg").length
  extra = of(events, "egg").filter(e => !e.kept)
  assert.ok(found >= wins / 40 / 3 && found <= wins / 40 * 3, `found ${found} of ${wins} wins`)
  for (const e of extra) assert.equal(e.money, 500)
  for (const e of of(events, "egg").filter(e => e.kept)) assert.ok(meadowBase.includes(e.species), "species " + e.species)
  const ids = of(events, "egg").filter(e => e.kept).map(e => e.id)
  assert.deepEqual(ids, ids.map((_, i) => i + 1))
  assert.ok(of(events, "hatched").length > 0)
})

test("a full egg basket turns a find into ₽ 500", () => {
  const eggs = [1, 2, 3].map(id => ({ id, species: 161, steps: 0, need: 1e9 }))
  let s = game(11, { catchRule: "off", eggs, nextEgg: 4 })
  s.team[0].level = 60
  let all = []
  for (let d = 1; d <= 8; d++) { const x = run(s, T0 + d * DAY); s = x.state; all = all.concat(x.events) }
  const finds = of(all, "egg")
  assert.ok(finds.length > 0)
  assert.ok(finds.every(e => !e.kept && e.money === 500))
  assert.equal(s.eggs.length, 3)
})

test("eggs walk pace × 60 steps a minute", () => {
  const egg = { id: 1, species: 161, steps: 0, need: 1e9 }
  const a = run(game(1, { eggs: [egg], nextEgg: 2 }), T0 + 10 * MIN)
  assert.equal(a.state.eggs[0].steps, 600)
  const b = run(game(1, { eggs: [egg], nextEgg: 2, recent: { "2026-12-06": 5 } }), T0 + 10 * MIN)
  assert.equal(b.state.eggs[0].steps, 900)
})

test("an egg hatches at its need into a Lv 5 member, in the team or the box", () => {
  const s = game(1, { eggs: [{ id: 4, species: 163, steps: 7200 - 60, need: 7200 }], nextEgg: 5 })
  const r = run(s, T0 + MIN)
  const h = of(r.events, "hatched")
  assert.equal(h.length, 1)
  assert.equal(h[0].egg, 4)
  assert.equal(h[0].where, "team")
  const m = r.state.team.find(x => x.uid === h[0].uid)
  assert.equal(m.species, 163)
  assert.deepEqual(m.met, { how: "hatched", route: "meadow", level: 5, date: "2026-12-06" })
  assert.equal(m.level, 5)
  assert.equal(m.shiny, h[0].shiny)
  assert.deepEqual(r.state.eggs, [])
  assert.ok(r.state.caught.includes(163) && r.state.seen.includes(163))

  const full = game(1, { eggs: [{ id: 1, species: 161, steps: 7199, need: 7200 }], nextEgg: 2 })
  for (let i = 0; i < 5; i++) full.team.push(Object.assign({}, full.team[0], { uid: 50 + i }))
  const boxed = of(run(full, T0 + MIN).events, "hatched")[0]
  assert.equal(boxed.where, "box")
  assert.equal(boxed.box, 0)
})

test("with every box full an egg waits at its need", () => {
  const s = game(1, { eggs: [{ id: 1, species: 161, steps: 7199, need: 7200 }], nextEgg: 2 })
  for (let i = 0; i < 5; i++) s.team.push(Object.assign({}, s.team[0], { uid: 50 + i }))
  s.boxes = s.boxes.map((b, k) => b.map((_, i) => Object.assign({}, s.team[0], { uid: 100 + k * 30 + i })))
  const r = run(s, T0 + MIN)
  assert.equal(of(r.events, "hatched").length, 0)
  assert.deepEqual(r.state.eggs, [{ id: 1, species: 161, steps: 7200, need: 7200 }])
  assert.equal(r.state.nextUid, s.nextUid)
})

test("hatchlings are shiny about 1 in 128", () => {
  // 5 saves of 800 eggs: 4000 hatchlings, each save's 965 places (team and boxes) hold its 800
  const eggs = Array.from({ length: 800 }, (_, i) => ({ id: i + 1, species: 161, steps: 7199, need: 7200 }))
  const h = [2, 3, 4, 5, 6].flatMap(seed => of(run(game(seed, { eggs, nextEgg: 801 }), T0 + MIN).events, "hatched"))
  assert.equal(h.length, 4000)
  const shiny = h.filter(e => e.shiny).length
  assert.ok(shiny >= 10 && shiny <= 70, "shiny " + shiny)
})

test("newEgg picks a base form of the given routes (the shop's egg) and numbers eggs", () => {
  const s = game(1, { nextEgg: 9 })
  const rand = I.rng(5, 5)
  const seen = new Set()
  for (let i = 0; i < 200; i++) {
    const e = plain(I.newEgg(s, DEX, rand, ["meadow", "lake"]))
    assert.ok(!DEX[e.species].from, "base form " + e.species)
    assert.equal(e.need, I.eggNeed(DEX, e.species))
    assert.equal(e.steps, 0)
    seen.add(e.species)
  }
  assert.equal(s.nextEgg, 209)
  assert.ok(seen.has(129) && seen.has(161))
  assert.ok(!seen.has(130))
  assert.equal(I.newEgg(s, DEX, rand, ["nowhere"]), null)
})
