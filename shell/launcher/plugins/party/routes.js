.pragma library
// Pokémon party: the routes the team walks, which wild Pokémon live on each, and the type chart. Pure: the Pokédex
// (dex.json, see dex.js) is an argument. See docs/specs/2026-12-05-party-idle-design.md.

// `badges`: how many gym badges open the route. `theme`: what the `:` bar's scene draws (trainer.js THEMES).
var ROUTES = [
    { id: "meadow", name: "Meadow", types: ["normal", "grass", "bug", "flying"], lo: 3, hi: 8, badges: 0, theme: "meadow" },
    { id: "woods", name: "Woods", types: ["bug", "grass", "poison"], lo: 6, hi: 12, badges: 1, theme: "woods" },
    { id: "cave", name: "Cave", types: ["rock", "ground", "steel"], lo: 10, hi: 18, badges: 2, theme: "cave" },
    { id: "lake", name: "Lake", types: ["water", "ice"], lo: 15, hi: 24, badges: 3, theme: "lake" },
    { id: "power", name: "Power Plant", types: ["electric", "steel"], lo: 20, hi: 30, badges: 4, theme: "power" },
    { id: "volcano", name: "Volcano", types: ["fire", "ground"], lo: 26, hi: 36, badges: 5, theme: "volcano" },
    { id: "tower", name: "Old Tower", types: ["ghost", "psychic", "dark", "fairy"], lo: 32, hi: 44, badges: 6, theme: "tower" },
    { id: "summit", name: "Summit", types: ["dragon", "ice", "flying", "fighting"], lo: 40, hi: 55, badges: 7, theme: "summit" }
]

var TYPES = ["normal", "fire", "water", "electric", "grass", "ice", "fighting", "poison", "ground", "flying",
             "psychic", "bug", "rock", "ghost", "dragon", "dark", "steel", "fairy"]

// Attacking type -> { defending type: multiplier }; every pair not listed is 1.
var CHART = {
    normal: { rock: 0.5, ghost: 0, steel: 0.5 },
    fire: { fire: 0.5, water: 0.5, grass: 2, ice: 2, bug: 2, rock: 0.5, dragon: 0.5, steel: 2 },
    water: { fire: 2, water: 0.5, grass: 0.5, ground: 2, rock: 2, dragon: 0.5 },
    electric: { water: 2, electric: 0.5, grass: 0.5, ground: 0, flying: 2, dragon: 0.5 },
    grass: { fire: 0.5, water: 2, grass: 0.5, poison: 0.5, ground: 2, flying: 0.5, bug: 0.5, rock: 2, dragon: 0.5, steel: 0.5 },
    ice: { fire: 0.5, water: 0.5, grass: 2, ice: 0.5, ground: 2, flying: 2, dragon: 2, steel: 0.5 },
    fighting: { normal: 2, ice: 2, poison: 0.5, flying: 0.5, psychic: 0.5, bug: 0.5, rock: 2, ghost: 0, dark: 2, steel: 2, fairy: 0.5 },
    poison: { grass: 2, poison: 0.5, ground: 0.5, rock: 0.5, ghost: 0.5, steel: 0, fairy: 2 },
    ground: { fire: 2, electric: 2, grass: 0.5, poison: 2, flying: 0, bug: 0.5, rock: 2, steel: 2 },
    flying: { electric: 0.5, grass: 2, fighting: 2, bug: 2, rock: 0.5, steel: 0.5 },
    psychic: { fighting: 2, poison: 2, psychic: 0.5, dark: 0, steel: 0.5 },
    bug: { fire: 0.5, grass: 2, fighting: 0.5, poison: 0.5, flying: 0.5, psychic: 2, ghost: 0.5, dark: 2, steel: 0.5, fairy: 0.5 },
    rock: { fire: 2, ice: 2, fighting: 0.5, ground: 0.5, flying: 2, bug: 2, steel: 0.5 },
    ghost: { normal: 0, psychic: 2, ghost: 2, dark: 0.5 },
    dragon: { dragon: 2, steel: 0.5, fairy: 0 },
    dark: { fighting: 0.5, psychic: 2, ghost: 2, dark: 0.5, fairy: 0.5 },
    steel: { fire: 0.5, water: 0.5, electric: 0.5, ice: 2, rock: 2, steel: 0.5, fairy: 2 },
    fairy: { fire: 0.5, fighting: 2, poison: 0.5, dragon: 2, dark: 2, steel: 0.5 }
}

// The attacker's best type against the defender: per attacking type, the product over the defender's types.
function typeMult(attackTypes, defendTypes) {
    const atk = attackTypes || [], def = defendTypes || []
    if (!atk.length) return 1
    let best = -1
    for (const a of atk) {
        const row = CHART[a] || {}
        let m = 1
        for (const d of def) if (row.hasOwnProperty(d)) m *= row[d]
        if (m > best) best = m
    }
    return best
}

function route(id) {
    for (const r of ROUTES) if (r.id === id) return r
    return null
}

// The routes open with the badges in `state` (one per gym won).
function unlocked(state) {
    const n = state && Array.isArray(state.badges) ? state.badges.length : 0
    return ROUTES.filter(function (r) { return r.badges <= n })
}

function ids(dex) {
    return Object.keys(dex || {}).map(Number).filter(function (n) { return n > 0 }).sort(function (a, b) { return a - b })
}

// The level `id` evolves at from its previous stage; 0 for a base form.
function evolveLevel(dex, id) {
    const e = dex && dex[id]
    if (!e || !e.from) return 0
    const prev = dex[e.from]
    for (const v of (prev && prev.evolves) || []) if (v.to === id) return v.level || 0
    return 0
}

function captureRate(e) { return typeof e.captureRate === "number" ? e.captureRate : 45 }
function rare(e) { return !!(e.legendary || e.mythical) }

// The wild Pokémon of a route: not legendary or mythical, one of the route's types, and a base form or an
// evolved form that evolves by the route's top level. Weight = capture rate (common ones show up more).
function pool(dex, routeId) {
    const r = route(routeId)
    if (!r) return []
    return ids(dex).filter(function (id) {
        const e = dex[id]
        if (rare(e)) return false
        if (!e.types.some(function (t) { return r.types.indexOf(t) >= 0 })) return false
        return !e.from || evolveLevel(dex, id) <= r.hi
    }).map(function (id) { return { id: id, weight: captureRate(dex[id]) } })
}

// Legendary and mythical species: the Summit's 1-in-100 encounters once all eight badges are won.
function legendaryPool(dex) {
    return ids(dex).filter(function (id) { return rare(dex[id]) })
}
