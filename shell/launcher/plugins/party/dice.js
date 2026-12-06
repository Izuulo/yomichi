.pragma library
// Pokémon party: the dice. Seeded, so the same seed and tick always give the same numbers.

function hash(a, b) {
    let h = (a >>> 0) ^ 0x9e3779b9
    h = Math.imul(h ^ (b >>> 0), 0x85ebca6b)
    h ^= h >>> 13
    h = Math.imul(h, 0xc2b2ae35)
    h ^= h >>> 16
    h = Math.imul(h ^ 0x27d4eb2f, 0x165667b1)
    h ^= h >>> 15
    return h >>> 0
}
// mulberry32 seeded with hash(seed, tick): a function giving numbers in [0, 1).
function rng(seed, tick) {
    let a = hash(seed, tick)
    return function () {
        a = (a + 0x6d2b79f5) >>> 0
        let t = a
        t = Math.imul(t ^ (t >>> 15), t | 1)
        t ^= t + Math.imul(t ^ (t >>> 7), t | 61)
        return ((t ^ (t >>> 14)) >>> 0) / 4294967296
    }
}
