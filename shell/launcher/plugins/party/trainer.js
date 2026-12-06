.pragma library
// The `:` bar's scene: our own pixel trainer (no copied art), the sky by the hour and each route's look.

// One char per pixel; "." is clear.
var PALETTE = {
    k: "#1d1b22",   // outline
    h: "#d8453a",   // cap
    H: "#a8322a",   // cap brim / shade
    a: "#4a3326",   // hair
    s: "#f2c49b",   // skin
    e: "#1d1b22",   // eye
    j: "#3d6fb6",   // jacket
    J: "#2c5390",   // jacket shade
    g: "#e2b33c",   // backpack
    p: "#3a3f4b",   // trousers
    b: "#7a4b32"    // boots
}

// The top 18 rows are the same in every frame; the legs walk. Side view, facing right.
var TOP = [
    "................",
    "......kkkk......",
    ".....khhhhk.....",
    "....khhhhhhk....",
    "....khhhhhhkkk..",
    "....kHHHHHHHHHk.",
    "....kaassssesk..",
    "....kaasssssssk.",
    ".....kassssssk..",
    "......kkssskk...",
    "....kkjjjjjjk...",
    "...kggkjjjjjjk..",
    "...kggkjjjjsjk..",
    "...kggkjjjjjsk..",
    "...kggkjjjjjk...",
    "....kkkJJJJJk...",
    ".....kppppppk...",
    ".....kppkkppk..."
]
var LEGS_PASS = [
    ".....kppk.kppk..",
    ".....kppk.kppk..",
    ".....kppk.kppk..",
    ".....kbbk.kbbk..",
    ".....kbbbkkbbbk.",
    "......kkk..kkk.."
]
var LEGS_STRIDE = [
    "....kppk..kppk..",
    "...kppk....kppk.",
    "..kppk......kppk",
    "..kbbk......kbbk",
    ".kbbbk.....kbbbk",
    "..kkk.......kkk."
]
// 4 walk frames of 16 x 24. `BOB[i]`: pixels the whole sprite sits lower in frame i (a step's bounce).
var FRAMES = [TOP.concat(LEGS_PASS), TOP.concat(LEGS_STRIDE), TOP.concat(LEGS_PASS), TOP.concat(LEGS_STRIDE)]
var BOB = [1, 0, 1, 0]
var W = 16
var H = 24

// The sky's [top, bottom] colours at a local hour (0-23, fractions allowed).
function skyColors(hour) {
    const h = ((hour % 24) + 24) % 24
    if (h < 5 || h >= 21) return ["#0d1330", "#25305a"]     // night
    if (h < 7) return ["#3b4a86", "#f0a07a"]                // dawn
    if (h < 18) return ["#4f8fdc", "#a9d4f5"]               // day
    return ["#3a3f7a", "#f08a5d"]                           // dusk
}
function isNight(hour) { const h = ((hour % 24) + 24) % 24; return h < 5 || h >= 21 }

// Each route's look: ground and grass colours and what scrolls in the middle.
var THEMES = {
    meadow:  { ground: "#5fa043", grass: "#3f7f2c", mid: "#7fbf5a", midKind: "hills" },
    woods:   { ground: "#4c8a3a", grass: "#2f6224", mid: "#2f5a2a", midKind: "trees" },
    cave:    { ground: "#6b5a4a", grass: "#4d4036", mid: "#4a3f36", midKind: "rocks", sky: ["#1f1a17", "#3a312a"] },
    lake:    { ground: "#c9b98a", grass: "#9c8c60", mid: "#3f7fc0", midKind: "water" },
    power:   { ground: "#8a8f80", grass: "#5d6256", mid: "#5a5f6a", midKind: "pylons" },
    volcano: { ground: "#6a3b2a", grass: "#4a2a1e", mid: "#8a3a22", midKind: "volcano" },
    tower:   { ground: "#4f4a5a", grass: "#37324a", mid: "#3c3352", midKind: "tower", sky: ["#1a1430", "#4a3a6a"] },
    summit:  { ground: "#e8eef2", grass: "#b8c6d0", mid: "#9fb0c0", midKind: "peaks" }
}
function theme(routeId) { return THEMES[routeId] || THEMES.meadow }

// A gym battle replayed in the scene: for each round the two meet, clash, and the loser drops; then the end card
// (badge or lost). -> [{ round, phase, ms }]
var REPLAY_MS = { meet: 550, clash: 450, result: 900, end: 2200 }
function replaySteps(rounds) {
    const out = []
    if (!rounds || !rounds.length) return out
    for (let i = 0; i < rounds.length; i++)
        for (const phase of ["meet", "clash", "result"]) out.push({ round: i, phase: phase, ms: REPLAY_MS[phase] })
    out.push({ round: rounds.length - 1, phase: "end", ms: REPLAY_MS.end })
    return out
}
