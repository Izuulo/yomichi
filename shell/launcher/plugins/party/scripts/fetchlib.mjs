// The pure parts of party-fetch.mjs: turning PokéAPI JSON into dex.json entries, and where sprites come from.
// Tested by tests/fetch.test.mjs without the network.

export const SPRITES = "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon"
export const STAND_IN = 30        // an evolution that doesn't go by level in the games (stone, trade, move...)
export const BABY_STAND_IN = 20   // a baby's friendship evolution: early, like in the games

export function idFromUrl(url) {
  const m = /\/(\d+)\/?$/.exec(String(url || ""))
  return m ? Number(m[1]) : 0
}

// One evolution step: the level it happens at in this game, and why (for the UI).
function step(details, fromBaby) {
  const ds = details && details.length ? details : [{}]
  const d = ds.find(x => x.min_level) || ds[0]
  const trigger = (d.trigger && d.trigger.name) || ""
  if (d.min_level) return { level: d.min_level, how: "level" }
  let how
  if (trigger === "use-item") how = (d.item && d.item.name) || "item"
  else if (trigger === "trade") how = "trade"
  else if (trigger === "level-up" && d.min_happiness) how = "friendship"
  else how = trigger || "other"
  return { level: fromBaby ? BABY_STAND_IN : STAND_IN, how }
}

// /evolution-chain/{id} -> { fromId: [{ to, level, how }] }
export function walkChain(json) {
  const out = {}
  const walk = node => {
    const from = idFromUrl(node.species && node.species.url)
    for (const child of node.evolves_to || []) {
      const to = idFromUrl(child.species && child.species.url)
      if (from && to) (out[from] ||= []).push({ to, ...step(child.evolution_details, !!node.is_baby) })
      walk(child)
    }
  }
  if (json && json.chain) walk(json.chain)
  return out
}

const clean = s => String(s || "").replace(/[\f\n\r­]+/g, " ").replace(/\s+/g, " ").trim()
const en = list => (list || []).filter(x => x.language && x.language.name === "en")

// /pokemon-species/{id} + its types -> a dex entry (without `evolves`, added from the chains)
export function speciesEntry(species, types) {
  const name = en(species.names)[0]
  const genus = en(species.genera)[0]
  const texts = en(species.flavor_text_entries)
  const text = texts.length ? clean(texts[texts.length - 1].flavor_text) : ""
  return {
    name: name ? name.name : "#" + species.id,
    types,
    genus: genus ? genus.genus : "",
    text,
    from: species.evolves_from_species ? idFromUrl(species.evolves_from_species.url) : null,
    captureRate: typeof species.capture_rate === "number" ? species.capture_rate : null,
    legendary: !!species.is_legendary,
    mythical: !!species.is_mythical,
  }
}

// The six stats in the games' order, as PokéAPI names them -> our short keys.
const STAT_KEYS = { "hp": "hp", "attack": "atk", "defense": "def", "special-attack": "spa", "special-defense": "spd",
                    "speed": "spe" }
const STAT_ORDER = ["hp", "atk", "def", "spa", "spd", "spe"]

// /pokemon/{id} -> { stats: [hp, atk, def, spa, spd, spe] (base), evYield: { only non-zero keys } }, or null
// when the response lacks any of the six.
export function pokemonStats(json) {
  const by = {}
  for (const s of (json && json.stats) || []) {
    const key = STAT_KEYS[s && s.stat && s.stat.name]
    if (key && typeof s.base_stat === "number") by[key] = s
  }
  if (!STAT_ORDER.every(k => by[k])) return null
  const evYield = {}
  for (const k of STAT_ORDER) if (by[k].effort > 0) evYield[k] = by[k].effort
  return { stats: STAT_ORDER.map(k => by[k].base_stat), evYield }
}

// A dex.json written before the idle game lacks catch rates and the legendary flags, one from before the Box lacks
// base stats, one from before battles lacks learnsets: the species step runs again. `moves` (moves.json, when
// passed) empty or missing: the moves step runs.
export function needsTopUp(dex, moves) {
  const entries = Object.values(dex || {})
  if (!entries.length) return false
  if (moves !== undefined && !Object.keys(moves || {}).length) return true
  return entries.some(e => !e || typeof e.captureRate !== "number" || !Array.isArray(e.stats) || !Array.isArray(e.learn))
}

// /pokemon/{id} -> [[level, moveId], ...]: the level-up moves of the newest version group that has any. Level 0
// means "learned on evolution" (PokéAPI's level 0 or the "evolution" method). A move listed twice keeps its lowest
// level. Sorted by level, then move id.
export function learnset(json) {
  const groups = new Map()
  for (const m of (json && json.moves) || []) {
    const id = idFromUrl(m.move && m.move.url)
    if (!id) continue
    for (const d of m.version_group_details || []) {
      const method = d.move_learn_method && d.move_learn_method.name
      if (method !== "level-up" && method !== "evolution") continue
      const g = idFromUrl(d.version_group && d.version_group.url)
      if (!groups.has(g)) groups.set(g, [])
      groups.get(g).push([method === "evolution" ? 0 : d.level_learned_at || 0, id])
    }
  }
  if (!groups.size) return []
  const best = new Map()
  for (const [level, id] of groups.get(Math.max(...groups.keys())))
    if (!best.has(id) || level < best.get(id)) best.set(id, level)
  return [...best].map(([id, level]) => [level, id]).sort((a, b) => a[0] - b[0] || a[1] - b[1])
}

const MOVE_STAT = { "attack": "atk", "defense": "def", "special-attack": "spa", "special-defense": "spd", "speed": "spe",
                    "accuracy": "acc", "evasion": "eva" }
const BAD_POISON = [92, 305]   // Toxic, Poison Fang: PokéAPI files them under "poison"

// /move/{id} -> a moves.json entry, or null.
export function moveEntry(json) {
  if (!json || !json.id) return null
  const name = en(json.names)[0]
  const texts = en(json.flavor_text_entries)
  const m = json.meta || {}
  const ailment = m.ailment && m.ailment.name && m.ailment.name !== "none" ? m.ailment.name : ""
  return {
    name: name ? name.name : json.name,
    type: (json.type && json.type.name) || "normal",
    cat: (json.damage_class && json.damage_class.name) || "status",
    power: json.power || 0,
    acc: json.accuracy || 0,
    pp: json.pp || 1,
    prio: json.priority || 0,
    target: (json.target && json.target.name) || "selected-pokemon",
    text: texts.length ? clean(texts[texts.length - 1].flavor_text) : "",
    meta: {
      category: (m.category && m.category.name) || "",
      ailment: ailment === "poison" && BAD_POISON.includes(json.id) ? "bad-poison" : ailment,
      ailmentChance: m.ailment_chance || 0,
      statChanges: (json.stat_changes || []).map(s => [MOVE_STAT[s.stat && s.stat.name], s.change]).filter(s => s[0]),
      statChance: m.stat_chance || 0,
      drain: m.drain || 0,
      healing: m.healing || 0,
      critRate: m.crit_rate || 0,
      flinch: m.flinch_chance || 0,
      minHits: m.min_hits || 0,
      maxHits: m.max_hits || 0,
      minTurns: m.min_turns || 0,
      maxTurns: m.max_turns || 0,
    },
  }
}

// Where a sprite comes from, best first: gen-5 animated, Showdown's animated, then the plain front sprite.
export function spriteUrls(id, shiny) {
  const s = shiny ? "shiny/" : ""
  return [
    `${SPRITES}/versions/generation-v/black-white/animated/${s}${id}.gif`,
    `${SPRITES}/other/showdown/${s}${id}.gif`,
    `${SPRITES}/${s}${id}.png`,
  ]
}
