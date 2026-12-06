.pragma library
// Pokémon party: stats like the games. Base stats come from the Pokédex (`stats`: hp, atk, def, spa, spd, spe),
// IVs (0–31) from the save's seed and the member's uid, EVs (≤ 252 each, ≤ 510 in all) from wins, and the nature
// raises one stat by 10% and lowers another. See docs/specs/2026-12-06-party-box-design.md.
.import "dice.js" as Dice

var KEYS = ["hp", "atk", "def", "spa", "spd", "spe"]
var NAMES = { hp: "HP", atk: "Attack", def: "Defense", spa: "Sp. Atk", spd: "Sp. Def", spe: "Speed" }
var SHORT = { hp: "HP", atk: "Atk", def: "Def", spa: "SpA", spd: "SpD", spe: "Spe" }
var EV_MAX = 252, EV_TOTAL = 510, IV_MAX = 31
var IV_SALT = 0x69767321

function n(up, down) { return { up: up, down: down } }
// Key order is the roll order (Party.roll picks by index): never reorder.
var NATURES = {
    Hardy: n("", ""), Docile: n("", ""), Serious: n("", ""), Bashful: n("", ""), Quirky: n("", ""),
    Timid: n("spe", "atk"), Hasty: n("spe", "def"), Jolly: n("spe", "spa"), Naive: n("spe", "spd"),
    Lonely: n("atk", "def"), Adamant: n("atk", "spa"), Naughty: n("atk", "spd"), Brave: n("atk", "spe"),
    Modest: n("spa", "atk"), Mild: n("spa", "def"), Rash: n("spa", "spd"), Quiet: n("spa", "spe"),
    Bold: n("def", "atk"), Impish: n("def", "spa"), Lax: n("def", "spd"), Relaxed: n("def", "spe"),
    Calm: n("spd", "atk"), Gentle: n("spd", "def"), Careful: n("spd", "spa"), Sassy: n("spd", "spe")
}

function natureEffect(name) {
    const e = NATURES.hasOwnProperty(name) ? NATURES[name] : null
    return e ? { up: e.up, down: e.down } : { up: "", down: "" }
}

function ivs(seed, uid) {
    const r = Dice.rng((seed ^ IV_SALT) >>> 0, uid)
    const out = {}
    for (const k of KEYS) out[k] = Math.min(IV_MAX, Math.floor(r() * (IV_MAX + 1)))
    return out
}
function zeroEvs() { const o = {}; for (const k of KEYS) o[k] = 0; return o }
function evTotal(evs) { let t = 0; for (const k of KEYS) t += (evs && evs[k]) || 0; return t }

function stat(key, base, iv, ev, level, nature) {
    const core = Math.floor((2 * base + iv + Math.floor(ev / 4)) * level / 100)
    if (key === "hp") return core + level + 10
    const e = natureEffect(nature)
    const mult = e.up === key ? 1.1 : e.down === key ? 0.9 : 1
    return Math.floor((core + 5) * mult + 1e-9)
}

function all(member, dex) {
    const e = dex && member ? dex[member.species] : null
    if (!e || !Array.isArray(e.stats) || e.stats.length !== 6) return null
    const iv = member.ivs || {}, ev = member.evs || {}
    const out = {}
    KEYS.forEach(function (k, i) { out[k] = stat(k, e.stats[i], iv[k] || 0, ev[k] || 0, member.level, member.nature) })
    return out
}

function addEvs(evs, yieldObj) {
    const out = {}
    for (const k of KEYS) out[k] = (evs && evs[k]) || 0
    let left = EV_TOTAL - evTotal(out)
    for (const k of KEYS) {
        const add = Math.max(0, Math.min((yieldObj && yieldObj[k]) || 0, EV_MAX - out[k], left))
        out[k] += add
        left -= add
    }
    return out
}
