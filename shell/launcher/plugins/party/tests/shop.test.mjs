// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import { load, plain } from "../../../tests/load.mjs"

const P = load(new URL("../party.js", import.meta.url).pathname)
const S = load(new URL("../shop.js", import.meta.url).pathname)
const St = load(new URL("../stats.js", import.meta.url).pathname)

const DEX = {
  1: { name: "Bulbasaur", types: ["grass", "poison"], from: null, captureRate: 45, evolves: [{ to: 2, level: 16, how: "level" }] },
  2: { name: "Ivysaur", types: ["grass", "poison"], from: 1, captureRate: 45, evolves: [{ to: 3, level: 32, how: "level" }] },
  3: { name: "Venusaur", types: ["grass", "poison"], from: 2, captureRate: 45, evolves: [] },
  10: { name: "Caterpie", types: ["bug"], from: null, captureRate: 255, evolves: [{ to: 11, level: 7, how: "level" }] },
  11: { name: "Metapod", types: ["bug"], from: 10, captureRate: 120, evolves: [] },
  16: { name: "Pidgey", types: ["normal", "flying"], from: null, captureRate: 255, evolves: [] },
  132: { name: "Ditto", types: ["normal"], from: null, captureRate: 35, evolves: [] },
  144: { name: "Articuno", types: ["ice", "flying"], from: null, captureRate: 3, legendary: true, evolves: [] },
  151: { name: "Mew", types: ["psychic"], from: null, captureRate: 45, mythical: true, evolves: [] },
  999: { name: "Nodata", types: ["normal"], from: null, evolves: [] },
}
const HARDY = { shiny: false, nature: "Hardy" }
const NOW = Date.UTC(2026, 11, 6, 12)

function game() {
  return plain(P.newGame("2026-12-05", 0, 1, HARDY, DEX, NOW, 7).state)
}

test("the shop's prices", () => {
  const price = id => S.ITEMS[id].price
  assert.deepEqual(["poke", "great", "ultra", "candy", "lure", "egg"].map(price), [200, 600, 1200, 2000, 500, 3000])
  assert.deepEqual(["poke", "great", "ultra"].map(id => S.ITEMS[id].mult), [1, 1.5, 2])
  const stones = Object.keys(S.ITEMS).filter(k => S.ITEMS[k].kind === "stone")
  assert.deepEqual(stones, ["fire-stone", "water-stone", "thunder-stone", "leaf-stone", "moon-stone", "sun-stone",
                            "shiny-stone", "dusk-stone"])
  assert.ok(stones.every(k => price(k) === 2000))
})

test("buy takes the money and fills the bag", () => {
  const s = game()
  const r = S.buy(s, "great", 1, NOW, DEX, () => 0)
  assert.equal(r.state.wallet, 400)
  assert.deepEqual(plain(r.state.bag), { poke: 5, great: 1 })
  assert.deepEqual(plain(r.events), [{ type: "shop", item: "great", n: 1, cost: 600 }])
  assert.equal(s.wallet, 1000)                      // the input is untouched
  const p = S.buy(s, "poke", 5, NOW, DEX, () => 0)
  assert.equal(p.state.wallet, 0)
  assert.equal(p.state.bag.poke, 10)
  assert.equal(S.buy(s, "candy", 1, NOW, DEX, () => 0).error, "Not enough money: ₽ 2,000 needed")
  assert.equal(S.buy(s, "nope", 1, NOW, DEX, () => 0).error, "No such item")
  assert.equal(S.buy(s, "poke", 0, NOW, DEX, () => 0).error, "Nothing to buy")
  const st = S.buy(Object.assign(s, { wallet: 5000 }), "moon-stone", 2, NOW, DEX, () => 0)
  assert.equal(st.state.bag["moon-stone"], 2)
  assert.equal(st.state.wallet, 1000)
})

test("a Lure adds an hour from now, or to the running one", () => {
  const s = game()
  const a = S.buy(s, "lure", 1, NOW, DEX, () => 0).state
  assert.equal(a.lureUntil, NOW + 3600000)
  const b = S.buy(plain(a), "lure", 1, NOW + 600000, DEX, () => 0).state
  assert.equal(b.lureUntil, NOW + 7200000)
  assert.equal(b.wallet, 0)
})

test("an egg holds a base form of the pool; steps by catch rate; three at most", () => {
  let s = game()
  s.wallet = 20000
  const pool = [{ id: 2, weight: 45 }, { id: 10, weight: 255 }, { id: 1, weight: 45 }, { id: 16, weight: 255 }]
  const r = S.buy(s, "egg", 2, NOW, DEX, (() => { const d = [0, 0.99]; return () => d.shift() })(), pool)
  s = plain(r.state)
  assert.deepEqual(s.eggs, [{ id: 1, species: 10, steps: 0, need: 7200 },          // 255 -> 7200 × 1
                            { id: 2, species: 16, steps: 0, need: 7200 }])
  assert.equal(s.nextEgg, 3)
  assert.equal(s.wallet, 14000)
  assert.deepEqual(plain(r.events)[0].eggs, [1, 2])
  const b = plain(S.buy(s, "egg", 1, NOW, DEX, () => 0.5, [1]).state)
  assert.deepEqual(b.eggs[2], { id: 3, species: 1, steps: 0, need: 7200 * 4 })     // 45 -> 1 + floor(210 / 64) = 4
  assert.equal(S.buy(b, "egg", 1, NOW, DEX, () => 0, pool).error, "You can carry 3 eggs")
  assert.equal(S.buy(game(), "egg", 1, NOW, DEX, () => 0, [2, 3]).error, "Not enough money: ₽ 3,000 needed")
  assert.equal(S.buy(Object.assign(game(), { wallet: 3000 }), "egg", 1, NOW, DEX, () => 0, [2, 3]).error,
               "No eggs for sale yet")
  assert.equal(S.eggNeed(DEX, 132), 7200 * 4)
})

test("speciesPrice: round100(500 + (255 − captureRate) × 40), nothing for legends or missing data", () => {
  assert.equal(S.speciesPrice(DEX, 16), 500)
  assert.equal(S.speciesPrice(DEX, 1), 8900)
  assert.equal(S.speciesPrice(DEX, 11), 5900)
  assert.equal(S.speciesPrice(DEX, 132), 9300)
  assert.equal(S.speciesPrice(DEX, 144), 0)
  assert.equal(S.speciesPrice(DEX, 151), 0)
  assert.equal(S.speciesPrice(DEX, 999), 0)
  assert.equal(S.speciesPrice(DEX, 4242), 0)
})

test("evolveLevel is the level it evolves at from its previous stage", () => {
  assert.equal(S.evolveLevel(DEX, 1), 0)
  assert.equal(S.evolveLevel(DEX, 2), 16)
  assert.equal(S.evolveLevel(DEX, 3), 32)
  assert.equal(S.evolveLevel(DEX, 4242), 0)
})

test("buySpecies: only seen species, at max(5, evolve level), team then box", () => {
  let s = game()
  s.wallet = 100000
  assert.equal(S.buySpecies(s, 2, DEX, HARDY, "2026-12-06").error, "You haven't seen Ivysaur yet")
  s.seen.push(2, 16, 144, 11)
  assert.equal(S.buySpecies(s, 144, DEX, HARDY, "2026-12-06").error, "Articuno can't be bought")
  assert.equal(S.buySpecies(s, 4242, DEX, HARDY, "2026-12-06").error, "Unknown Pokémon")
  assert.equal(S.buySpecies(Object.assign(plain(s), { wallet: 8800 }), 2, DEX, HARDY, "2026-12-06").error,
               "Not enough money: ₽ 8,900 needed")
  const r = S.buySpecies(s, 2, DEX, { shiny: true, nature: "Jolly" }, "2026-12-06")
  const t = plain(r.state)
  assert.equal(t.wallet, 100000 - 8900)
  assert.deepEqual(t.team[1], { uid: 2, species: 2, nickname: "", level: 16, xp: 0, shiny: true, nature: "Jolly",
                                joined: "2026-12-06", waiting: false, ivs: plain(St.ivs(7, 2)),
                                evs: { hp: 0, atk: 0, def: 0, spa: 0, spd: 0, spe: 0 },
                                met: { how: "bought", route: "", level: 16, date: "2026-12-06" } })
  assert.deepEqual(plain(r.events), [{ type: "joined", uid: 2, species: 2, shiny: true, where: "team", price: 8900 }])
  assert.ok(t.caught.includes(2))
  const pid = plain(S.buySpecies(t, 16, DEX, HARDY, "2026-12-06").state)
  assert.equal(pid.team[2].level, 5)
  let full = pid
  for (let i = 0; i < 3; i++) full = plain(S.buySpecies(full, 16, DEX, HARDY, "2026-12-06").state)
  assert.equal(full.team.length, 6)
  const box = S.buySpecies(full, 11, DEX, HARDY, "2026-12-06")
  assert.equal(box.state.boxes[0][0].level, 7)
  assert.equal(box.state.boxes[0][0].met.level, 7)
  assert.equal(plain(box.events)[0].where, "box")
  assert.equal(plain(box.events)[0].box, 0)
  assert.equal(S.BOX_MAX, undefined)
  const packed = plain(box.state)
  packed.boxes = packed.boxes.map((b, k) => b.map((_, i) => ({ ...packed.team[1], uid: 100 + k * 30 + i })))
  packed.nextUid = 2000
  assert.equal(S.buySpecies(packed, 11, DEX, HARDY, "2026-12-06").error, "The boxes are full")
})

test("Rare Candy: one level, uses the candy, settles evolutions", () => {
  let s = game()
  assert.equal(S.useCandy(s, 1, DEX).error, "No Rare Candy")
  s.bag.candy = 2
  s.team[0].level = 15
  s.team[0].xp = 40
  const r = S.useCandy(s, 1, DEX)
  const t = plain(r.state)
  assert.equal(t.team[0].level, 16)
  assert.equal(t.team[0].xp, 40)
  assert.equal(t.team[0].species, 2)
  assert.equal(t.bag.candy, 1)
  assert.deepEqual(plain(r.events), [{ type: "level", uid: 1, species: 1, from: 15, to: 16 },
                                     { type: "evolved", uid: 1, from: 1, to: 2 }])
  const u = plain(S.useCandy(t, 1, DEX).state)
  assert.equal(u.team[0].level, 17)
  assert.equal(u.bag.candy, undefined)
  assert.equal(S.useCandy(s, 9, DEX).error, "No such Pokémon")
  const boxed = plain(P.join(t, 132, DEX, HARDY, "2026-12-05").state)
  const inBox = plain(P.move(boxed, 2, { where: "box", box: 1, slot: 2 }).state)
  assert.equal(plain(S.useCandy(inBox, 2, DEX).state).boxes[1][2].level, 6)
  s.team[0].level = 100
  assert.equal(S.useCandy(s, 1, DEX).error, "Bulbasaur is at the top level")
})

test("release pays level × 10 and keeps the last team member", () => {
  let s = game()
  assert.equal(S.release(s, 1).error, "The team needs one Pokémon")
  s = plain(P.join(s, 132, DEX, HARDY, "2026-12-05").state)
  s.team[1].level = 23
  const r = S.release(s, 2)
  assert.equal(r.state.wallet, 1230)
  assert.deepEqual(plain(r.state.team).map(m => m.uid), [1])
  assert.deepEqual(plain(r.events), [{ type: "released", uid: 2, species: 132, level: 23, money: 230 }])
  assert.ok(r.state.caught.includes(132))           // the Pokédex remembers
  s = plain(P.toBox(s, 2, 3).state)
  assert.equal(s.boxes[3][0].uid, 2)
  const out = plain(S.release(s, 2).state)
  assert.equal(out.boxes[3][0], null)
  assert.equal(out.boxes.length, 32)
  assert.equal(P.find(out, 2), null)
  assert.equal(S.release(s, 7).error, "No such Pokémon")
})

test("sync pays ₽ 100 per new contribution once and keeps the last three days", () => {
  const s = game()
  const days = { "2026-12-03": 9, "2026-12-05": 4, "2026-12-06": 3 }
  const a = P.sync(s, days, DEX, "2026-12-06")
  assert.equal(a.state.wallet, 1000 + 700)
  assert.equal(a.state.moneyHanded, 700)
  assert.ok(plain(a.events).some(e => e.type === "money" && e.amount === 700))
  assert.deepEqual(plain(a.state.recent), { "2026-12-04": 0, "2026-12-05": 4, "2026-12-06": 3 })
  const b = P.sync(plain(a.state), days, DEX, "2026-12-06")
  assert.equal(b.state.wallet, 1700)
  assert.ok(!plain(b.events).some(e => e.type === "money"))
  const c = P.sync(plain(b.state), Object.assign({}, days, { "2026-12-07": 2 }), DEX, "2026-12-07")
  assert.equal(c.state.wallet, 1900)
  assert.deepEqual(plain(c.state.recent), { "2026-12-05": 4, "2026-12-06": 3, "2026-12-07": 2 })
})

test("a migrated save's old contributions don't pay", () => {
  const v1 = { version: 1, start: "2026-12-05", baseline: 0, xpHanded: 0, contributions: 5, team: [
    { uid: 1, species: 1, nickname: "", level: 5, xp: 0, shiny: false, nature: "Hardy", joined: "2026-12-05" }] }
  const s = plain(P.fromText(JSON.stringify(v1), "2026-12-06", NOW, 1).state)
  const r = P.sync(s, { "2026-12-05": 5 }, DEX, "2026-12-06")
  assert.equal(r.state.wallet, 1000)
  const more = P.sync(s, { "2026-12-05": 6 }, DEX, "2026-12-06")
  assert.equal(more.state.wallet, 1100)
})
