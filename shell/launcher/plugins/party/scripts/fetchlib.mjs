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

const en = list => (list || []).filter(x => x.language && x.language.name === "en")

// /pokemon-species/{id} + its types -> a dex entry (without `evolves`, added from the chains)
export function speciesEntry(species, types) {
  const name = en(species.names)[0]
  const genus = en(species.genera)[0]
  const texts = en(species.flavor_text_entries)
  const text = texts.length ? texts[texts.length - 1].flavor_text.replace(/[\f\n\r­]+/g, " ").replace(/\s+/g, " ").trim() : ""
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
// base stats: the species step runs again.
export function needsTopUp(dex) {
  const entries = Object.values(dex || {})
  return entries.length > 0 && entries.some(e => !e || typeof e.captureRate !== "number" || !Array.isArray(e.stats))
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
