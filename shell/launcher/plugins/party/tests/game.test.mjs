// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import { load, plain } from "../../../tests/load.mjs"

const P = load(new URL("../party.js", import.meta.url).pathname)
const St = load(new URL("../stats.js", import.meta.url).pathname)
const ZERO = { hp: 0, atk: 0, def: 0, spa: 0, spd: 0, spe: 0 }

// A tiny dex: Pichu -> Pikachu (lv 20, friendship stand-in) -> Raichu (lv 30), Bulbasaur 16 -> Ivysaur 32 -> Venusaur,
// Eevee branches (water / thunder stone, friendship at 30), Ditto doesn't evolve.
const DEX = {
  172: { name: "Pichu", types: ["electric"], from: null, evolves: [{ to: 25, level: 20, how: "friendship" }] },
  25: { name: "Pikachu", types: ["electric"], from: 172, evolves: [{ to: 26, level: 30, how: "thunder-stone" }] },
  26: { name: "Raichu", types: ["electric"], from: 25, evolves: [] },
  1: { name: "Bulbasaur", types: ["grass", "poison"], from: null, evolves: [{ to: 2, level: 16, how: "level" }] },
  2: { name: "Ivysaur", types: ["grass", "poison"], from: 1, evolves: [{ to: 3, level: 32, how: "level" }] },
  3: { name: "Venusaur", types: ["grass", "poison"], from: 2, evolves: [] },
  133: { name: "Eevee", types: ["normal"], from: null,
         evolves: [{ to: 134, level: 30, how: "water-stone" }, { to: 135, level: 30, how: "thunder-stone" },
                   { to: 196, level: 30, how: "friendship" }] },
  134: { name: "Vaporeon", types: ["water"], from: 133, evolves: [] },
  196: { name: "Espeon", types: ["psychic"], from: 133, evolves: [] },
  135: { name: "Jolteon", types: ["electric"], from: 133, evolves: [] },
  132: { name: "Ditto", types: ["normal"], from: null, evolves: [] },
}
const HARDY = { shiny: false, nature: "Hardy" }

function game() {
  return plain(P.newGame("2026-12-05", 100, 1, HARDY, DEX).state)
}

test("roll uses the dice for shiny (1 in 64) and nature", () => {
  assert.deepEqual(plain(P.roll(() => 0)), { shiny: true, nature: "Hardy" })
  assert.equal(P.roll(() => 0.5).shiny, false)
  assert.equal(P.roll(() => 0.999).nature, Object.keys(P.NATURES)[24])
})

test("newGame forms a team of one at level 5 with today's count as the baseline", () => {
  const s = game()
  assert.equal(s.version, 3)
  assert.equal(s.box, undefined)
  assert.equal(s.boxes.length, 32)
  assert.ok(s.boxes.every(b => b.length === 30 && b.every(x => x === null)))
  assert.equal(s.start, "2026-12-05")
  assert.equal(s.baseline, 100)
  assert.equal(s.xpHanded, 0)
  assert.equal(s.team.length, 1)
  assert.deepEqual(s.team[0], { uid: 1, species: 1, nickname: "", level: 5, xp: 0, shiny: false, nature: "Hardy",
                                joined: "2026-12-05", waiting: false, ivs: plain(St.ivs(0, 1)), evs: ZERO,
                                met: { how: "starter", route: "", level: 5, date: "2026-12-05" } })
  assert.deepEqual(plain(P.newGame("2026-12-05", 0, 1, HARDY, DEX, 0, 77).state).team[0].ivs, plain(St.ivs(77, 1)))
  assert.deepEqual(s.caught, [1])
  assert.deepEqual(s.seen, [1])
  assert.equal(s.nextUid, 2)
})

test("only the first of a chain may join; the seventh goes to the box", () => {
  let s = game()
  assert.equal(P.join(s, 2, DEX, HARDY, "2026-12-05").error, "Ivysaur evolves from Bulbasaur")
  assert.equal(P.join(s, 9999, DEX, HARDY, "2026-12-05").error, "Unknown Pokémon")
  for (let i = 0; i < 5; i++) s = plain(P.join(s, 132, DEX, HARDY, "2026-12-05").state)
  assert.equal(s.team.length, 6)
  const r = P.join(s, 172, DEX, { shiny: true, nature: "Jolly" }, "2026-12-06")
  assert.equal(r.state.team.length, 6)
  assert.equal(r.state.boxes[0][0].uid, 7)
  assert.deepEqual(plain(r.state.boxes[0][0].met), { how: "joined", route: "", level: 5, date: "2026-12-06" })
  assert.deepEqual(plain(r.events), [{ type: "joined", uid: 7, species: 172, shiny: true, where: "box", box: 0 }])
  assert.deepEqual(plain(r.state.caught), [1, 132, 172])
})

test("join: the boxes are full", () => {
  let s = game()
  for (let i = 0; i < 5; i++) s = plain(P.join(s, 132, DEX, HARDY, "2026-12-05").state)
  let uid = 100
  s.boxes = s.boxes.map(b => b.map(() => ({ ...s.team[1], uid: uid++ })))
  s.nextUid = uid
  assert.equal(P.join(s, 132, DEX, HARDY, "2026-12-05").error, "The boxes are full")
})

test("member: IVs from the seed and uid, zero EVs, met when given", () => {
  const met = { how: "caught", route: "meadow", level: 4, date: "2026-12-06" }
  const m = plain(P.member(4, 25, HARDY, "2026-12-06", met, 9))
  assert.deepEqual(m.ivs, plain(St.ivs(9, 4)))
  assert.deepEqual(m.evs, ZERO)
  assert.deepEqual(m.met, met)
  assert.equal(plain(P.member(4, 25, HARDY, "2026-12-06")).met, undefined)
})

test("fillMember keeps good IVs, EVs and met, and repairs bad ones", () => {
  const base = { uid: 3, species: 25, level: 9, xp: 1 }
  const ivs = { hp: 31, atk: 0, def: 7, spa: 8, spd: 9, spe: 10 }
  const evs = { hp: 252, atk: 252, def: 6, spa: 0, spd: 0, spe: 0 }
  const met = { how: "hatched", route: "cave", level: 5, date: "2026-12-06" }
  const good = plain(P.fillMember({ ...base, ivs, evs, met }, 5))
  assert.deepEqual([good.ivs, good.evs, good.met], [ivs, evs, met])
  const fresh = plain(P.fillMember(base, 5))
  assert.deepEqual(fresh.ivs, plain(St.ivs(5, 3)))
  assert.deepEqual(fresh.evs, ZERO)
  assert.equal(fresh.met, undefined)
  for (const bad of [{ ...ivs, hp: 32 }, { ...ivs, atk: 1.5 }, { hp: 1 }, "x", null])
    assert.deepEqual(plain(P.fillMember({ ...base, ivs: bad }, 5)).ivs, plain(St.ivs(5, 3)))
  for (const bad of [{ ...evs, def: 7 }, { ...evs, hp: 253 }, { ...evs, spa: -1 }, { hp: 1 }, 4])
    assert.deepEqual(plain(P.fillMember({ ...base, evs: bad }, 5)).evs, ZERO)
  for (const bad of [{ ...met, how: "stolen" }, { ...met, route: 3 }, { ...met, level: "5" }, { ...met, date: null }, "x"])
    assert.equal(plain(P.fillMember({ ...base, met: bad }, 5)).met, undefined)
  assert.deepEqual(plain(P.fillMember({ ...base, met: { ...met, extra: 1 } }, 5)).met, met)
})

test("find, at, members, move and setWall go through the boxes", () => {
  let s = game()
  for (const sp of [132, 172]) s = plain(P.join(s, sp, DEX, HARDY, "2026-12-05").state)
  s = plain(P.move(s, 2, { where: "box", box: 3, slot: 7 }).state)
  assert.deepEqual(plain(P.find(s, 2)), { where: "box", box: 3, slot: 7 })
  assert.equal(P.at(s, P.find(s, 2)).uid, 2)
  assert.deepEqual(plain(P.members(s)).map(m => m.uid), [1, 3, 2])
  assert.equal(P.move(s, 1, { where: "box", box: 0, slot: 0 }).error, undefined)
  s = plain(P.move(s, 2, { where: "team", index: 9 }).state)
  assert.deepEqual(s.team.map(m => m.uid), [1, 3, 2])
  for (let i = 0; i < 3; i++) s = plain(P.join(s, 132, DEX, HARDY, "2026-12-05").state)
  s = plain(P.join(s, 132, DEX, HARDY, "2026-12-05").state)
  assert.equal(P.move(s, P.members(s)[6].uid, { where: "team", index: 6 }).error, "The team is full")
  assert.equal(plain(P.setWall(s, 2, 9).state).boxWalls[2], 9)
  assert.equal(P.setWall(s, 32, 9).error, "No such slot")
  // evolve, rename and candy reach a boxed member
  s = plain(P.move(s, 1, { where: "box", box: 5, slot: 5 }).state)
  s = plain(P.rename(s, 1, "Bulby").state)
  assert.equal(s.boxes[5][5].nickname, "Bulby")
})

test("addXp levels up across several levels and stops at 100", () => {
  const m = { uid: 1, species: 132, level: 5, xp: 0 }
  const r = P.addXp(m, P.levelCost(5) + P.levelCost(6) + 3)
  assert.equal(r.member.level, 7)
  assert.equal(r.member.xp, 3)
  const top = P.addXp({ uid: 1, species: 132, level: 99, xp: 0 }, 10 ** 7)
  assert.equal(top.member.level, 100)
  assert.equal(top.member.xp, 0)
})

test("share: leader 60 % and the rest equally; Exp. Share splits equally; natures don't change XP", () => {
  assert.deepEqual(plain(P.share(1000, [{ nature: "Hardy" }], false)), [1000])
  assert.deepEqual(plain(P.share(1000, [{ nature: "Hardy" }, { nature: "Hardy" }, { nature: "Hardy" }], false)), [600, 200, 200])
  assert.deepEqual(plain(P.share(900, [{ nature: "Hardy" }, { nature: "Jolly" }, { nature: "Bold" }], true)), [300, 300, 300])
})

test("sync hands out the difference and is idempotent", () => {
  const s = game()
  const days = { "2026-12-05": 110, "2026-12-06": 20 }      // 10 counted on the 5th, 20 on the 6th
  const a = P.sync(s, days, DEX, "2026-12-06")
  assert.equal(a.state.contributions, 30)
  assert.equal(a.state.xpHanded, 100 + 220)
  assert.equal(a.state.team[0].xp, 320)
  const b = P.sync(plain(a.state), days, DEX, "2026-12-06")
  assert.equal(b.state.xpHanded, 320)
  assert.equal(b.state.team[0].xp, 320)
  assert.deepEqual(plain(b.events), [])
})

test("sync recounts offline days and never takes XP back", () => {
  const s = game()
  const a = P.sync(s, { "2026-12-05": 110 }, DEX, "2026-12-05")
  assert.equal(a.state.xpHanded, 100)
  // three days later, the days in between arrive at once
  const b = P.sync(plain(a.state), { "2026-12-05": 110, "2026-12-06": 1, "2026-12-07": 1, "2026-12-08": 1 }, DEX, "2026-12-08")
  assert.equal(b.state.xpHanded, 100 + 11 + 12 + 13)   // streak 2, 3, 4
  // a past day drops (a repo made private): nothing is taken back, nothing handed out
  const c = P.sync(plain(b.state), { "2026-12-05": 100 }, DEX, "2026-12-08")
  assert.equal(c.state.xpHanded, b.state.xpHanded)
  assert.equal(c.state.team[0].xp, b.state.team[0].xp)
  assert.equal(c.state.contributions, b.state.contributions)
})

test("sync evolves single-way Pokémon, possibly twice, and reports levels", () => {
  let s = game()
  s.team[0].level = 15
  s.team[0].xp = 0
  s.contributions = 90
  s.team[0].shiny = true
  // 20 days of 400: enough XP to go from 15 past 32
  const days = { "2026-12-05": 100 + 20 }
  for (const d of P.dayRange("2026-12-06", "2026-12-25")) days[d] = 400
  const r = P.sync(s, days, DEX, "2026-12-25")
  const m = r.state.team[0]
  assert.ok(m.level >= 32, `level ${m.level}`)
  assert.equal(m.species, 3)
  assert.equal(m.shiny, true)
  const types = plain(r.events).map(e => e.type)
  assert.deepEqual(types.filter(t => t === "evolved").length, 2)
  assert.ok(types.includes("level"))
  assert.ok(!types.includes("badge"))     // badges come from gyms now
  assert.deepEqual(plain(r.state.caught).sort((x, y) => x - y), [1, 2, 3])
})

test("a branched evolution waits for a choice, then evolve() takes one", () => {
  let s = plain(P.newGame("2026-12-05", 0, 133, HARDY, DEX).state)
  s.team[0].level = 29
  s.team[0].xp = 300
  const r = P.sync(s, { "2026-12-05": 200 }, DEX, "2026-12-05")
  const m = r.state.team[0]
  assert.equal(m.species, 133)
  assert.equal(m.waiting, true)
  assert.ok(plain(r.events).some(e => e.type === "canEvolve" && e.uid === 1))
  // a second sync doesn't announce it again
  const again = P.sync(plain(r.state), { "2026-12-05": 210 }, DEX, "2026-12-05")
  assert.ok(!plain(again.events).some(e => e.type === "canEvolve"))
  assert.equal(P.evolve(plain(r.state), 1, 26, DEX).error, "Eevee can't evolve into that")
  const e = P.evolve(plain(r.state), 1, 196, DEX)
  assert.equal(e.state.team[0].species, 196)
  assert.equal(e.state.team[0].waiting, false)
  assert.deepEqual(plain(e.events), [{ type: "evolved", uid: 1, from: 133, to: 196 }])
})

test("choices lists reached branches for a waiting member", () => {
  const s = plain(P.newGame("2026-12-05", 0, 133, HARDY, DEX).state)
  s.team[0].level = 30
  assert.deepEqual(plain(P.choices(s.team[0], DEX)).map(c => c.to), [196])
  s.team[0].level = 10
  assert.deepEqual(plain(P.choices(s.team[0], DEX)), [])
})

test("a stone evolution is offered only with the stone, at any level", () => {
  const s = plain(P.newGame("2026-12-05", 0, 133, HARDY, DEX).state)
  const m = s.team[0]
  assert.deepEqual(plain(P.choices(m, DEX, {})), [])
  assert.deepEqual(plain(P.choices(m, DEX, { "thunder-stone": 1 })).map(c => c.to), [135])
  m.level = 40
  assert.deepEqual(plain(P.choices(m, DEX, { "thunder-stone": 1, "water-stone": 0 })).map(c => c.to), [135, 196])
})

test("settle never takes a stone evolution, even with the stone in the bag", () => {
  const s = plain(P.newGame("2026-12-05", 0, 172, HARDY, DEX).state)
  s.bag["thunder-stone"] = 1
  const m = s.team[0]
  m.level = 35
  const events = []
  P.settle(s, m, DEX, events)
  assert.equal(m.species, 25)                 // Pichu -> Pikachu by level, not on to Raichu
  assert.equal(m.waiting, false)
  assert.deepEqual(plain(events), [{ type: "evolved", uid: 1, from: 172, to: 25 }])
  assert.equal(s.bag["thunder-stone"], 1)
})

test("evolve with a stone uses one", () => {
  const s = plain(P.newGame("2026-12-05", 0, 133, HARDY, DEX).state)
  assert.equal(P.evolve(s, 1, 135, DEX).error, "Eevee can't evolve into that")
  s.bag["thunder-stone"] = 2
  s.bag["water-stone"] = 1
  const a = plain(P.evolve(s, 1, 135, DEX).state)
  assert.equal(a.team[0].species, 135)
  assert.equal(a.team[0].level, 5)
  assert.equal(a.bag["thunder-stone"], 1)
  assert.ok(a.caught.includes(135))
  const b = plain(P.evolve(s, 1, 134, DEX).state)
  assert.equal(b.bag["water-stone"], undefined)
  assert.equal(b.bag["thunder-stone"], 2)
})

test("management: leader, move, box and back, nicknames, Exp. Share", () => {
  let s = game()
  for (const sp of [132, 172]) s = plain(P.join(s, sp, DEX, HARDY, "2026-12-05").state)
  assert.deepEqual(s.team.map(m => m.uid), [1, 2, 3])
  s = plain(P.makeLeader(s, 3).state)
  assert.deepEqual(s.team.map(m => m.uid), [3, 1, 2])
  s = plain(P.moveSlot(s, 3, 1).state)
  assert.deepEqual(s.team.map(m => m.uid), [1, 3, 2])
  s = plain(P.moveSlot(s, 1, -1).state)          // already first: unchanged
  assert.deepEqual(s.team.map(m => m.uid), [1, 3, 2])
  s = plain(P.toBox(s, 3).state)
  assert.deepEqual(s.team.map(m => m.uid), [1, 2])
  assert.equal(s.boxes[0][0].uid, 3)
  s = plain(P.fromBox(s, 3).state)
  assert.deepEqual(s.team.map(m => m.uid), [1, 2, 3])
  assert.equal(s.boxes[0][0], null)
  s = plain(P.toBox(s, 2, 4).state)
  assert.equal(s.boxes[4][0].uid, 2)
  s = plain(P.fromBox(s, 2).state)
  s = plain(P.moveSlot(s, 2, -1).state)
  assert.deepEqual(s.team.map(m => m.uid), [1, 2, 3])
  assert.equal(P.toBox(plain(P.newGame("2026-12-05", 0, 1, HARDY, DEX).state), 1).error, "The team needs one Pokémon")
  s = plain(P.rename(s, 2, "  Sparky the Great Mouse  ").state)
  assert.equal(s.team[1].nickname, "Sparky the G")
  s = plain(P.rename(s, 2, "   ").state)
  assert.equal(s.team[1].nickname, "")
  assert.equal(P.setExpShare(s, true).state.expShare, true)
  assert.equal(P.rename(s, 99, "x").error, "No such Pokémon")
})

test("fromBox refuses a full team", () => {
  let s = game()
  for (let i = 0; i < 6; i++) s = plain(P.join(s, 132, DEX, HARDY, "2026-12-05").state)
  assert.equal(s.boxes[0][0].uid, 7)
  assert.equal(P.fromBox(s, 7).error, "The team is full")
})

test("teamLevel sums the team only", () => {
  let s = game()
  for (let i = 0; i < 6; i++) s = plain(P.join(s, 132, DEX, HARDY, "2026-12-05").state)
  assert.equal(P.teamLevel(s), 30)
})
