.pragma library
// Pokémon party: the moves a member knows. Up to 4 { id, pp } (pp = the share of the move's max PP left, 0–1), in
// learn order: a new move takes a free slot or replaces the oldest (slot 0). Data: dex[id].learn = [[level, moveId]]
// (level 0 = learned on evolution) and moves.json (moves). `learnedTo` is the level the member's moves are brought
// up to. Pure apart from catchUp/onEvolve/teach, which change the member they get (settle's style).
// See docs/specs/2026-12-06-party-battles-design.md.

var MAX = 4

function learnOf(dex, species) {
    const e = dex ? dex[species] : null
    return e && Array.isArray(e.learn) ? e.learn : null
}

// Move ids learned at or below `level`, in learn order.
function learnedAt(dex, species, level) {
    const out = []
    for (const x of learnOf(dex, species) || []) if (x[0] <= level && out.indexOf(x[1]) < 0) out.push(x[1])
    return out
}

// What a Pokémon of this species and level knows when it's new: the last 4 learned, full PP.
function initial(dex, species, level) {
    return learnedAt(dex, species, level).slice(-MAX).map(function (id) { return { id: id, pp: 1 } })
}

// Teaches `id` (in place). -> null when already known, else the id that was forgotten (0 for a free slot).
function teach(m, id) {
    if (!Array.isArray(m.moves)) m.moves = []
    if (m.moves.some(function (x) { return x.id === id })) return null
    const forgot = m.moves.length >= MAX ? m.moves.shift().id : 0
    m.moves.push({ id: id, pp: 1 })
    return forgot
}

function learnOne(m, id, events) {
    const forgot = teach(m, id)
    if (forgot !== null && events) events.push({ type: "learned", uid: m.uid, species: m.species, move: id, forgot: forgot })
}

// Brings a member's moves up to its level (in place). The first time (no learnedTo): the initial four, quietly.
// After that each move learned in (learnedTo, level] is taught and reported. Without a learnset: nothing (old data).
function catchUp(m, dex, events) {
    const learn = learnOf(dex, m.species)
    if (!learn) return
    if (!m.learnedTo || !Array.isArray(m.moves)) {
        m.moves = initial(dex, m.species, m.level)
        m.learnedTo = m.level
        return
    }
    if (m.level <= m.learnedTo) return
    for (const x of learn) if (x[0] > m.learnedTo && x[0] <= m.level) learnOne(m, x[1], events)
    m.learnedTo = m.level
}

// Just evolved (m.species is the new form): the new form's evolution moves (level 0) and moves at exactly this
// level, like the games. A member without moves yet gets its initial four instead.
function onEvolve(m, dex, events) {
    const learn = learnOf(dex, m.species)
    if (!learn) return
    if (!m.learnedTo || !Array.isArray(m.moves)) { catchUp(m, dex, events); return }
    for (const x of learn) if (x[0] === 0 || x[0] === m.level) learnOne(m, x[1], events)
    m.learnedTo = m.level
}

function info(moves, id) { return moves && moves[id] ? moves[id] : null }
function maxPp(moves, id) { const m = info(moves, id); return m ? m.pp : 0 }
