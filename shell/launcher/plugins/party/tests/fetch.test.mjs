// node --test plugins/party/tests
import { test } from "node:test"
import assert from "node:assert/strict"
import { idFromUrl, walkChain, speciesEntry, spriteUrls, needsTopUp, pokemonStats, learnset, moveEntry } from "../scripts/fetchlib.mjs"

const sp = (id, name) => ({ name, url: `https://pokeapi.co/api/v2/pokemon-species/${id}/` })

test("idFromUrl reads the trailing number", () => {
  assert.equal(idFromUrl("https://pokeapi.co/api/v2/pokemon-species/25/"), 25)
  assert.equal(idFromUrl("https://pokeapi.co/api/v2/evolution-chain/10"), 10)
  assert.equal(idFromUrl("nope"), 0)
})

test("walkChain: levels, stand-ins for stones and friendship, branches", () => {
  // the shape of /evolution-chain/{id}: Pichu (baby, friendship) -> Pikachu (thunder stone) -> Raichu
  const pichu = { chain: { species: sp(172, "pichu"), is_baby: true, evolution_details: [], evolves_to: [
    { species: sp(25, "pikachu"), is_baby: false,
      evolution_details: [{ trigger: { name: "level-up" }, min_level: null, min_happiness: 220 }],
      evolves_to: [{ species: sp(26, "raichu"), is_baby: false,
        evolution_details: [{ trigger: { name: "use-item" }, item: { name: "thunder-stone" }, min_level: null }],
        evolves_to: [] }] }] } }
  assert.deepEqual(walkChain(pichu), {
    172: [{ to: 25, level: 20, how: "friendship" }],
    25: [{ to: 26, level: 30, how: "thunder-stone" }],
  })
  const wurmple = { chain: { species: sp(265, "wurmple"), is_baby: false, evolution_details: [], evolves_to: [
    { species: sp(266, "silcoon"), evolution_details: [{ trigger: { name: "level-up" }, min_level: 7 }], evolves_to: [] },
    { species: sp(268, "cascoon"), evolution_details: [{ trigger: { name: "level-up" }, min_level: 7 }], evolves_to: [] },
    { species: sp(999, "x"), evolution_details: [{ trigger: { name: "trade" } }], evolves_to: [] },
    { species: sp(998, "y"), evolution_details: [{ trigger: { name: "level-up" }, known_move: { name: "x" } }], evolves_to: [] },
  ] } }
  assert.deepEqual(walkChain(wurmple)[265], [
    { to: 266, level: 7, how: "level" }, { to: 268, level: 7, how: "level" },
    { to: 999, level: 30, how: "trade" }, { to: 998, level: 30, how: "level-up" }])
})

test("walkChain prefers the detail that has a level when there are several", () => {
  const c = { chain: { species: sp(1, "a"), evolution_details: [], evolves_to: [
    { species: sp(2, "b"), evolution_details: [{ trigger: { name: "use-item" }, item: { name: "x" } },
                                               { trigger: { name: "level-up" }, min_level: 22 }], evolves_to: [] }] } }
  assert.deepEqual(walkChain(c)[1], [{ to: 2, level: 22, how: "level" }])
})

test("speciesEntry takes the English name, genus and newest text, and the types", () => {
  const species = {
    id: 25, names: [{ name: "ピカチュウ", language: { name: "ja" } }, { name: "Pikachu", language: { name: "en" } }],
    genera: [{ genus: "Mouse Pokémon", language: { name: "en" } }],
    flavor_text_entries: [
      { flavor_text: "Old\ntext.", language: { name: "en" } },
      { flavor_text: "Alt", language: { name: "de" } },
      { flavor_text: "When it is\fangered,\nit discharges.", language: { name: "en" } }],
    evolves_from_species: sp(172, "pichu"),
    capture_rate: 190, is_legendary: false, is_mythical: false,
  }
  assert.deepEqual(speciesEntry(species, ["electric"]), {
    name: "Pikachu", types: ["electric"], genus: "Mouse Pokémon", text: "When it is angered, it discharges.", from: 172,
    captureRate: 190, legendary: false, mythical: false,
  })
  const bare = speciesEntry({ id: 1, names: [], genera: [], flavor_text_entries: [], evolves_from_species: null }, [])
  assert.equal(bare.name, "#1")
  assert.equal(bare.captureRate, null)
})

test("speciesEntry reads catch rate and the legendary / mythical flags", () => {
  const base = { names: [], genera: [], flavor_text_entries: [], evolves_from_species: null }
  const mewtwo = speciesEntry({ ...base, id: 150, capture_rate: 3, is_legendary: true, is_mythical: false }, ["psychic"])
  assert.deepEqual([mewtwo.captureRate, mewtwo.legendary, mewtwo.mythical], [3, true, false])
  const mew = speciesEntry({ ...base, id: 151, capture_rate: 45, is_legendary: false, is_mythical: true }, ["psychic"])
  assert.deepEqual([mew.captureRate, mew.legendary, mew.mythical], [45, false, true])
})

test("needsTopUp: a dex without catch rates gets the species step again", () => {
  assert.equal(needsTopUp({}), false)
  assert.equal(needsTopUp({ 1: { name: "Bulbasaur" } }), true)
  assert.equal(needsTopUp({ 1: { captureRate: 45 }, 2: { captureRate: null } }), true)
  const st = [1, 2, 3, 4, 5, 6]
  assert.equal(needsTopUp({ 1: { captureRate: 45, stats: st, learn: [] }, 2: { captureRate: 0, stats: st, learn: [] } }), false)
})

test("needsTopUp: a dex without base stats gets the species step again", () => {
  assert.equal(needsTopUp({ 1: { captureRate: 45 } }), true)
  assert.equal(needsTopUp({ 1: { captureRate: 45, stats: [1, 2, 3, 4, 5, 6], learn: [] } }), false)
})

const bulbasaurStats = [
  { base_stat: 45, effort: 0, stat: { name: "hp" } },
  { base_stat: 49, effort: 0, stat: { name: "attack" } },
  { base_stat: 49, effort: 0, stat: { name: "defense" } },
  { base_stat: 65, effort: 1, stat: { name: "special-attack" } },
  { base_stat: 65, effort: 0, stat: { name: "special-defense" } },
  { base_stat: 45, effort: 0, stat: { name: "speed" } },
]

test("pokemonStats: base stats in hp atk def spa spd spe order, EV yield with only non-zero keys", () => {
  assert.deepEqual(pokemonStats({ stats: bulbasaurStats }), { stats: [45, 49, 49, 65, 65, 45], evYield: { spa: 1 } })
})

test("pokemonStats: the order comes from the names, not the array", () => {
  const shuffled = [5, 2, 0, 4, 1, 3].map(i => bulbasaurStats[i])
  assert.deepEqual(pokemonStats({ stats: shuffled }), { stats: [45, 49, 49, 65, 65, 45], evYield: { spa: 1 } })
  const speedy = bulbasaurStats.map(s => s.stat.name === "speed" ? { ...s, effort: 2 } :
                                        s.stat.name === "hp" ? { ...s, effort: 1 } : { ...s, effort: 0 })
  assert.deepEqual(pokemonStats({ stats: speedy.reverse() }).evYield, { hp: 1, spe: 2 })
})

test("pokemonStats: missing or incomplete stats give null", () => {
  assert.equal(pokemonStats(null), null)
  assert.equal(pokemonStats({}), null)
  assert.equal(pokemonStats({ stats: [] }), null)
  assert.equal(pokemonStats({ stats: bulbasaurStats.slice(0, 5) }), null)
})

test("spriteUrls: gen-5 animated, then Showdown, then the plain sprite", () => {
  const base = "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon"
  assert.deepEqual(spriteUrls(25, false), [
    `${base}/versions/generation-v/black-white/animated/25.gif`, `${base}/other/showdown/25.gif`, `${base}/25.png`])
  assert.deepEqual(spriteUrls(25, true), [
    `${base}/versions/generation-v/black-white/animated/shiny/25.gif`, `${base}/other/showdown/shiny/25.gif`,
    `${base}/shiny/25.png`])
})

test("needsTopUp: a dex without learnsets, or no moves.json, gets topped up", () => {
  const e = { captureRate: 45, stats: [1, 2, 3, 4, 5, 6] }
  assert.equal(needsTopUp({ 1: e }), true)
  assert.equal(needsTopUp({ 1: { ...e, learn: [] } }), false)
  assert.equal(needsTopUp({ 1: { ...e, learn: [] } }, {}), true)
  assert.equal(needsTopUp({ 1: { ...e, learn: [] } }, null), true)
  assert.equal(needsTopUp({ 1: { ...e, learn: [] } }, { 33: {} }), false)
  assert.equal(needsTopUp({}, {}), false)
})

const vg = id => ({ url: `https://pokeapi.co/api/v2/version-group/${id}/` })
const how = name => ({ name })
const lm = (id, details) => ({ move: { url: `https://pokeapi.co/api/v2/move/${id}/` }, version_group_details: details })
const at = (level, method, group) => ({ level_learned_at: level, move_learn_method: how(method), version_group: vg(group) })

test("learnset: level-up moves of the newest version group, evolution moves at 0, sorted, no duplicates", () => {
  const json = { moves: [
    lm(33, [at(1, "level-up", 20), at(1, "level-up", 25)]),
    lm(85, [at(26, "level-up", 25)]),
    lm(44, [at(0, "level-up", 25)]),
    lm(55, [at(0, "evolution", 25)]),
    lm(14, [at(0, "machine", 25)]),
    lm(98, [at(9, "level-up", 20)]),
    lm(45, [at(20, "level-up", 25), at(1, "level-up", 25)]),
  ] }
  assert.deepEqual(learnset(json), [[0, 44], [0, 55], [1, 33], [1, 45], [26, 85]])
  assert.deepEqual(learnset({ moves: [lm(98, [at(9, "level-up", 20)])] }), [[9, 98]])
  assert.deepEqual(learnset({ moves: [] }), [])
  assert.deepEqual(learnset(null), [])
})

const en = (name) => [{ name, language: { name: "en" } }, { name: "x", language: { name: "de" } }]
const META0 = { category: { name: "damage" }, ailment: { name: "none" }, ailment_chance: 0, stat_chance: 0, drain: 0,
                healing: 0, crit_rate: 0, flinch_chance: 0, min_hits: null, max_hits: null, min_turns: null, max_turns: null }

test("moveEntry: the fields the engine reads", () => {
  const thunderbolt = { id: 85, name: "thunderbolt", names: en("Thunderbolt"), type: { name: "electric" },
    damage_class: { name: "special" }, power: 90, accuracy: 100, pp: 15, priority: 0, target: { name: "selected-pokemon" },
    stat_changes: [], flavor_text_entries: [{ flavor_text: "Old.", language: { name: "en" } },
                                            { flavor_text: "A strong electric\nblast.", language: { name: "en" } }],
    meta: { ...META0, category: { name: "damage+ailment" }, ailment: { name: "paralysis" }, ailment_chance: 10 } }
  assert.deepEqual(moveEntry(thunderbolt), { name: "Thunderbolt", type: "electric", cat: "special", power: 90, acc: 100,
    pp: 15, prio: 0, target: "selected-pokemon", text: "A strong electric blast.",
    meta: { category: "damage+ailment", ailment: "paralysis", ailmentChance: 10, statChanges: [], statChance: 0, drain: 0,
            healing: 0, critRate: 0, flinch: 0, minHits: 0, maxHits: 0, minTurns: 0, maxTurns: 0 } })

  const toxic = { ...thunderbolt, id: 92, names: en("Toxic"), type: { name: "poison" }, damage_class: { name: "status" },
    power: null, accuracy: 90, pp: 10, meta: { ...META0, category: { name: "ailment" }, ailment: { name: "poison" } } }
  const t = moveEntry(toxic)
  assert.deepEqual([t.cat, t.power, t.acc, t.meta.ailment], ["status", 0, 90, "bad-poison"])

  const sd = { ...thunderbolt, id: 14, names: en("Swords Dance"), type: { name: "normal" }, damage_class: { name: "status" },
    power: null, accuracy: null, pp: 20, target: { name: "user" }, stat_changes: [{ change: 2, stat: { name: "attack" } }],
    meta: { ...META0, category: { name: "net-good-stats" } } }
  const s = moveEntry(sd)
  assert.deepEqual([s.acc, s.target, s.meta.ailment, s.meta.statChanges], [0, "user", "", [["atk", 2]]])

  const fury = { ...thunderbolt, id: 31, meta: { ...META0, min_hits: 2, max_hits: 5 } }
  assert.deepEqual([moveEntry(fury).meta.minHits, moveEntry(fury).meta.maxHits], [2, 5])
  assert.equal(moveEntry(null), null)
})
