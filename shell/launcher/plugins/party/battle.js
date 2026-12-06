.pragma library
// Pokémon party: the battle engine. Two sides of up to six fighters each fight a turn-based battle in the style of
// the games (damage formula, STAB, type chart, crits, stages, the major statuses, confusion, PP, Struggle), picked by
// a simple AI with the player's tactics. Pure: the dice (`rand`) and the data (dex.json, moves.json) are arguments,
// so the same fight with the same dice always plays out the same. Not in B1: abilities, held items, weather, two-turn
// moves (one turn), OHKO and field moves (never picked), Protect, Substitute, trapping.
// See docs/specs/2026-12-06-party-battles-design.md.
.import "routes.js" as Routes
.import "stats.js" as Stats
.import "moves.js" as Moves

var MAX_TURNS = 200
var WILD_IV = 10, GYM_IV = 20
var CRIT = [1 / 24, 1 / 8, 1 / 2, 1]
var AILMENT = { burn: "brn", poison: "psn", "bad-poison": "tox", paralysis: "par", sleep: "slp", freeze: "frz", confusion: "conf" }
var IMMUNE = { brn: ["fire"], par: ["electric"], frz: ["ice"], psn: ["poison", "steel"], tox: ["poison", "steel"] }
var GIVEN = { brn: " was burned!", psn: " was poisoned!", tox: " was badly poisoned!",
              par: " is paralyzed! It may be unable to move!", slp: " fell asleep!", frz: " was frozen solid!" }
var SKIP = ["ohko", "force-switch", "field-effect", "whole-field-effect", "unique", "swagger"]
var SELF = ["user", "users-field", "user-and-allies", "all-allies", "user-or-ally", "ally"]
var STAGES = ["atk", "def", "spa", "spd", "spe", "acc", "eva"]
var STAT = { atk: "Attack", def: "Defense", spa: "Sp. Atk", spd: "Sp. Def", spe: "Speed", acc: "accuracy", eva: "evasiveness" }
var STRUGGLE = { id: 0, name: "Struggle", type: "", cat: "physical", power: 50, acc: 0, pp: 1, prio: 0,
                 target: "selected-pokemon", meta: { category: "damage" } }

// ---- numbers ----
function damage(o) {
    if (o.eff === 0) return 0
    let d = Math.floor(Math.floor(Math.floor(2 * o.level / 5 + 2) * o.power * o.atk / o.def) / 50) + 2
    if (o.crit) d = Math.floor(d * 1.5)
    d = Math.floor(d * (85 + Math.min(15, Math.floor(o.roll * 16))) / 100)
    if (o.stab) d = Math.floor(d * 1.5)
    d = Math.floor(d * o.eff)
    if (o.burned) d = Math.floor(d / 2)
    return Math.max(1, d)
}
function stageMult(s) { return s >= 0 ? (2 + s) / 2 : 2 / (2 - s) }
function accMult(s) { return s >= 0 ? (3 + s) / 3 : 3 / (3 - s) }
function clampStage(x) { return Math.max(-6, Math.min(6, x)) }
function speed(f) { return f.stats.spe * stageMult(f.stages.spe) * (f.status === "par" ? 0.5 : 1) }
function hitCount(meta, rand) {
    const lo = meta.minHits || 0, hi = meta.maxHits || 0
    if (!lo || !hi) return 1
    if (lo === 2 && hi === 5) { const x = rand(); return x < 0.35 ? 2 : x < 0.7 ? 3 : x < 0.85 ? 4 : 5 }
    if (lo === hi) return lo
    return lo + Math.floor(rand() * (hi - lo + 1))
}
function hpShare(f) { return f.maxHp > 0 ? f.hp / f.maxHp : 0 }

// ---- moves ----
function metaOf(mv) { return mv.meta || {} }
function isSelf(mv) { return SELF.indexOf(mv.target) >= 0 }
// Whether the AI may pick it: damage moves (not OHKO), and status moves with an effect B1 knows.
function usable(mv) {
    if (!mv) return false
    const meta = metaOf(mv)
    if (meta.category === "ohko") return false
    if (mv.power > 0) return true
    if (SKIP.indexOf(meta.category) >= 0) return false
    return (meta.healing || 0) > 0 || !!AILMENT[meta.ailment] || (meta.statChanges || []).length > 0
}
// The fallback for a fighter without moves data: a 50-power hit of its first type, physical or special by its stats.
function fallback(f) {
    return { id: -1, name: "Tackle", type: f.types[0] || "normal", cat: f.stats.atk >= f.stats.spa ? "physical" : "special",
             power: 50, acc: 100, pp: 99, prio: 0, target: "selected-pokemon", meta: { category: "damage" } }
}
function moveAt(f, id, ctx) { return id === -1 ? fallback(f) : Moves.info(ctx.moves, id) }

// ---- fighters ----
function reset(f) {
    f.stages = {}
    for (const k of STAGES) f.stages[k] = 0
    f.conf = 0
    f.sleep = f.status === "slp" ? -1 : 0          // −1: asleep from before, its turns are rolled on its first turn
    f.tox = 0
    f.flinch = false
}
function fighter(m, dex, moves, opts) {
    const o = opts || {}
    const e = (dex && dex[m.species]) || {}
    const stats = Stats.all(m, dex) || { hp: 10 + m.level, atk: 5, def: 5, spa: 5, spd: 5, spe: 5 }
    const share = typeof m.hp === "number" ? m.hp : 1
    const list = []
    for (const x of m.moves || []) {
        const max = Moves.maxPp(moves, x.id)
        if (!max) continue
        const pp = typeof x.pp === "number" ? x.pp : 1
        list.push({ id: x.id, pp: Math.floor(max * pp + 1e-9), max: max })
    }
    const f = { uid: m.uid || 0, species: m.species, name: m.nickname || e.name || "#" + m.species, level: m.level,
                shiny: !!m.shiny, types: e.types || ["normal"], stats: stats, maxHp: stats.hp,
                hp: share <= 0 ? 0 : Math.max(1, Math.ceil(stats.hp * share - 1e-9)), status: m.status || "",
                moves: list.length ? list : [{ id: -1, pp: 99, max: 99 }],
                style: o.style || "balanced", ban: o.ban || [], ability: null, item: null,
                switched: false, used: {}, statusNew: false, down: false }
    reset(f)
    return f
}
// A wild or gym Pokémon: Hardy, every IV `iv`, no EVs, the last four moves it learned by `level`.
function foe(dex, moves, species, level, iv) {
    const ivs = {}
    for (const k of Stats.KEYS) ivs[k] = iv
    return fighter({ uid: 0, species: species, level: level, nature: "Hardy", ivs: ivs, evs: Stats.zeroEvs(),
                     moves: Moves.initial(dex, species, level) }, dex, moves)
}
function canGive(f, code) {
    if (code === "conf") return f.conf === 0
    if (f.status) return false
    return !(IMMUNE[code] || []).some(function (t) { return f.types.indexOf(t) >= 0 })
}

// ---- the AI ----
function estimate(f, t, mv) {
    const meta = metaOf(mv)
    const phys = mv.cat !== "special"
    const ak = phys ? "atk" : "spa", dk = phys ? "def" : "spd"
    const eff = mv.type ? Routes.typeMult([mv.type], t.types) : 1
    if (eff === 0) return 0
    const base = Math.floor(Math.floor(2 * f.level / 5 + 2) * mv.power * f.stats[ak] * stageMult(f.stages[ak])
                            / (t.stats[dk] * stageMult(t.stages[dk]))) / 50 + 2
    const stab = mv.type && f.types.indexOf(mv.type) >= 0 ? 1.5 : 1
    const lo = meta.minHits || 0, hi = meta.maxHits || 0
    const hits = !lo || !hi ? 1 : lo === 2 && hi === 5 ? 3.1 : (lo + hi) / 2
    const acc = mv.acc > 0 ? mv.acc / 100 : 1
    return base * 0.925 * stab * eff * hits * acc * (phys && f.status === "brn" ? 0.5 : 1)
}
function score(f, t, mv) {
    const meta = metaOf(mv)
    if (mv.power > 0) {
        const est = estimate(f, t, mv)
        return Math.min(100, 100 * est / Math.max(1, t.hp)) + (est >= t.hp ? 100 : 0)
    }
    if (f.style === "aggressive") return 0
    let s = 0
    if ((meta.healing || 0) > 0 && f.hp < f.maxHp * 0.4) s = 60
    const code = AILMENT[meta.ailment]
    if (code && !isSelf(mv) && canGive(t, code)) s = Math.max(s, 35)
    if ((meta.statChanges || []).length && !f.used[mv.id] && f.hp > f.maxHp * 0.7) s = Math.max(s, 25)
    return f.style === "support" ? s * 2 : s
}
// The slot to use, or −1 for Struggle. Banned moves only when nothing else is left; the top two within 10 % are a
// coin flip (the coin is always thrown, so the dice stay in step).
function choose(f, t, ctx, rand) {
    const open = [], banned = []
    f.moves.forEach(function (m, i) {
        if (m.pp < 1 || !usable(moveAt(f, m.id, ctx))) return
        if (f.ban.indexOf(m.id) >= 0) banned.push(i); else open.push(i)
    })
    const list = open.length ? open : banned
    const coin = rand()
    if (!list.length) return -1
    const scored = list.map(function (i) { return { i: i, s: score(f, t, moveAt(f, f.moves[i].id, ctx)) } })
    scored.sort(function (x, y) { return y.s - x.s || x.i - y.i })
    if (scored.length > 1 && scored[0].s > 0 && scored[1].s >= scored[0].s * 0.9 && coin < 0.5) return scored[1].i
    return scored[0].i
}
// The type of `f`'s strongest damage move with PP left, or "".
function threat(f, ctx) {
    let best = "", power = 0
    for (const m of f.moves) {
        const mv = moveAt(f, m.id, ctx)
        if (m.pp < 1 || !mv || !(mv.power > 0) || !mv.type) continue
        const p = mv.power * (f.types.indexOf(mv.type) >= 0 ? 1.5 : 1)
        if (p > power) { power = p; best = mv.type }
    }
    return best
}

// ---- the battle ----
function cur(S) { return S.fighters[S.active] }
function alive(S) { return S.fighters.some(function (f) { return f.hp > 0 }) }
function label(S, f) { return S.kind === "you" ? f.name : S.kind === "wild" ? "The wild " + f.name : "The foe's " + f.name }
function inner(S, f) { return label(S, f).replace(/^The /, "the ") }
function sendText(S, f) {
    return S.kind === "you" ? "Go! " + f.name + "!" : S.kind === "wild" ? "A wild " + f.name + " appeared!"
                            : "The gym leader sent out " + f.name + "!"
}
function hook(B, name, arg) {
    const h = B.ctx.hooks
    return h && typeof h[name] === "function" ? h[name](arg) : undefined
}
function snap(S) {
    return [S.fighters.map(function (f) { return f.hp }), S.fighters.map(function (f) { return f.status })]
}
function log(B, S, f, kind, extra, text) {
    const e = { t: B.turn, side: S.id, who: S.fighters.indexOf(f), kind: kind, text: text }
    for (const k in extra) e[k] = extra[k]
    const a = snap(B.a), b = snap(B.b)
    e.s = [B.a.active, a[0], a[1], B.b.active, b[0], b[1]]
    B.log.push(e)
    B.faced[B.b.active] = cur(B.a).uid
}
function faint(B, S, f) {
    if (f.hp > 0 || f.down) return
    f.down = true
    log(B, S, f, "faint", {}, label(S, f) + " fainted!")
}
function heal(f, n) { f.hp = Math.min(f.maxHp, f.hp + n) }
function hurt(f, n) { const d = Math.min(n, f.hp); f.hp -= d; return d }

function give(B, S, f, code) {
    if (f.hp <= 0 || !canGive(f, code)) return false
    if (code === "conf") {
        f.conf = 2 + Math.floor(B.rand() * 4)
        log(B, S, f, "status", { status: "conf" }, label(S, f) + " became confused!")
        return true
    }
    f.status = code
    f.statusNew = true
    if (code === "slp") f.sleep = 1 + Math.floor(B.rand() * 3)
    if (code === "tox") f.tox = 0
    log(B, S, f, "status", { status: code }, label(S, f) + GIVEN[code])
    return true
}
// One stat change, with its line. Returns false only when `f` has fainted.
function raise(B, S, f, k, n) {
    if (f.hp <= 0 || !f.stages.hasOwnProperty(k)) return false
    const to = clampStage(f.stages[k] + n)
    const d = to - f.stages[k]
    const who = label(S, f) + "'s " + STAT[k]
    f.stages[k] = to
    log(B, S, f, "status", { stat: k, stage: to },
        who + (d === 0 ? (n > 0 ? " won't go any higher!" : " won't go any lower!")
               : d >= 2 ? " rose sharply!" : d === 1 ? " rose!" : d === -1 ? " fell!" : " harshly fell!"))
    return true
}

// Whether `f` may move this turn (sleep, freeze, paralysis, confusion, flinch), with the lines.
function canAct(B, S, f) {
    const who = label(S, f)
    if (f.flinch) { f.flinch = false; log(B, S, f, "cant", {}, who + " flinched!"); return false }
    if (f.status === "slp") {
        if (f.sleep < 0) f.sleep = 1 + Math.floor(B.rand() * 3)
        if (f.sleep > 0) { f.sleep--; log(B, S, f, "cant", {}, who + " is fast asleep."); return false }
        f.status = ""
        log(B, S, f, "status", { status: "" }, who + " woke up!")
    }
    if (f.status === "frz") {
        if (B.rand() < 0.2) { f.status = ""; log(B, S, f, "status", { status: "" }, who + " thawed out!") }
        else { log(B, S, f, "cant", {}, who + " is frozen solid!"); return false }
    }
    if (f.status === "par" && B.rand() < 0.25) { log(B, S, f, "cant", {}, who + " is paralyzed! It can't move!"); return false }
    if (f.conf > 0) {
        f.conf--
        if (f.conf === 0) log(B, S, f, "status", {}, who + " snapped out of its confusion!")
        else {
            log(B, S, f, "status", {}, who + " is confused!")
            if (B.rand() < 1 / 3) {
                const d = hurt(f, damage({ level: f.level, power: 40, atk: f.stats.atk * stageMult(f.stages.atk),
                                           def: f.stats.def * stageMult(f.stages.def), stab: false, eff: 1, crit: false,
                                           burned: false, roll: B.rand() }))
                log(B, S, f, "cant", { dmg: d }, "It hurt itself in its confusion!")
                faint(B, S, f)
                return false
            }
        }
    }
    return true
}

function doMove(B, S, f, i, first) {
    const T = S.foe, t = cur(T)
    if (!canAct(B, S, f)) return
    const slot = i >= 0 ? f.moves[i] : null
    const mv = slot ? moveAt(f, slot.id, B.ctx) : STRUGGLE
    if (slot) slot.pp = Math.max(0, slot.pp - 1)
    f.used[mv.id] = true
    const meta = metaOf(mv)
    const self = isSelf(mv)
    const who = label(S, f)
    const kind = slot ? "move" : "struggle"
    const used = who + " used " + mv.name + "!"
    if (!self && t.hp <= 0) { log(B, S, f, kind, { move: mv.id, dmg: 0 }, used + " But there was no target..."); return }
    if (!self && mv.acc > 0) {
        const p = mv.acc / 100 * accMult(f.stages.acc) / accMult(t.stages.eva)
        if (B.rand() >= p) { log(B, S, f, "miss", { move: mv.id }, used + " It missed!"); return }
    }

    if (mv.power > 0) {
        const eff = mv.type ? Routes.typeMult([mv.type], t.types) : 1
        if (eff === 0) {
            log(B, S, f, kind, { move: mv.id, dmg: 0, eff: 0, crit: false }, used + " It doesn't affect " + inner(T, t) + "...")
            return
        }
        const phys = mv.cat !== "special"
        const ak = phys ? "atk" : "spa", dk = phys ? "def" : "spd"
        const hits = hitCount(meta, B.rand)
        let total = 0, n = 0, crits = 0
        for (let h = 0; h < hits && t.hp > 0; h++) {
            const crit = B.rand() < CRIT[Math.min(3, meta.critRate || 0)]
            const as = crit ? Math.max(0, f.stages[ak]) : f.stages[ak]
            const ds = crit ? Math.min(0, t.stages[dk]) : t.stages[dk]
            let d = damage({ level: f.level, power: mv.power, atk: f.stats[ak] * stageMult(as), def: t.stats[dk] * stageMult(ds),
                             stab: !!mv.type && f.types.indexOf(mv.type) >= 0, eff: eff, crit: crit,
                             burned: phys && f.status === "brn", roll: B.rand() })
            const hd = hook(B, "onDamage", { user: f, target: t, move: mv, dmg: d })
            if (typeof hd === "number") d = hd
            total += hurt(t, d)
            n++
            if (crit) crits++
        }
        log(B, S, f, kind, { move: mv.id, dmg: total, eff: eff, crit: crits > 0, hits: n },
            used + (eff > 1 ? " It's super effective!" : eff < 1 ? " It's not very effective..." : "")
                 + (crits ? " A critical hit!" : "") + (n > 1 ? " It hit " + n + " times!" : ""))
        faint(B, T, t)
        if (!slot) {
            hurt(f, Math.max(1, Math.floor(f.maxHp / 4)))
            log(B, S, f, "status", {}, who + " is damaged by recoil!")
            faint(B, S, f)
        } else if (meta.drain && total > 0 && f.hp > 0) {
            const amt = Math.max(1, Math.floor(total * Math.abs(meta.drain) / 100))
            if (meta.drain > 0) { heal(f, amt); log(B, S, f, "status", {}, label(T, t) + " had its energy drained!") }
            else { hurt(f, amt); log(B, S, f, "status", {}, who + " is damaged by recoil!"); faint(B, S, f) }
        }
        const code = AILMENT[meta.ailment]
        if (code && t.hp > 0 && (meta.ailmentChance || 0) > 0 && B.rand() * 100 < meta.ailmentChance) give(B, T, t, code)
        const changes = meta.statChanges || []
        if (changes.length && B.rand() * 100 < (meta.statChance || 100)) {
            for (const c of changes) {
                const toUser = meta.category === "damage+raise" ? true : meta.category === "damage+lower" ? false : c[1] > 0
                if (toUser) raise(B, S, f, c[0], c[1]); else raise(B, T, t, c[0], c[1])
            }
        }
        if (meta.flinch && first && t.hp > 0 && B.rand() * 100 < meta.flinch) t.flinch = true
        return
    }

    // a status move
    log(B, S, f, kind, { move: mv.id, dmg: 0 }, used)
    let did = false
    if ((meta.healing || 0) > 0 && f.hp < f.maxHp) {
        heal(f, Math.max(1, Math.floor(f.maxHp * meta.healing / 100)))
        log(B, S, f, "status", {}, who + " regained health!")
        did = true
    }
    const code = AILMENT[meta.ailment]
    if (code && ((meta.ailmentChance || 0) === 0 || B.rand() * 100 < meta.ailmentChance))
        did = (self ? give(B, S, f, code) : give(B, T, t, code)) || did
    for (const c of meta.statChanges || []) did = (self ? raise(B, S, f, c[0], c[1]) : raise(B, T, t, c[0], c[1])) || did
    if (!did) log(B, S, f, "status", {}, "But it failed!")
}

function doSwitch(B, S, to, vol) {
    const old = cur(S)
    let text = ""
    if (vol) {
        old.switched = true
        for (const k of STAGES) old.stages[k] = 0
        old.conf = 0
        text = (S.kind === "you" ? old.name + ", come back! " : label(S, old) + " was withdrawn. ")
    }
    S.active = to
    const f = cur(S)
    log(B, S, f, vol ? "switch" : "send", vol ? { vol: true } : {}, text + sendText(S, f))
    hook(B, "onSwitchIn", { side: S, fighter: f })
}
// A voluntary switch the tactics ask for now: the bench index, or −1.
function wantSwitch(B, S) {
    const f = cur(S)
    if (f.switched || f.hp <= 0) return -1
    const bench = []
    S.fighters.forEach(function (x, i) { if (i !== S.active && x.hp > 0) bench.push(i) })
    if (!bench.length) return -1
    if (S.switchBelow > 0 && f.hp * 100 < f.maxHp * S.switchBelow) {
        let best = bench[0]
        for (const i of bench) if (hpShare(S.fighters[i]) > hpShare(S.fighters[best])) best = i
        if (hpShare(S.fighters[best]) > hpShare(f)) return best
    }
    if (S.switchMatchup) {
        const ty = threat(cur(S.foe), B.ctx)
        if (ty && Routes.typeMult([ty], f.types) > 1)
            for (const i of bench) if (Routes.typeMult([ty], S.fighters[i].types) < 1) return i
    }
    return -1
}
// Who comes in after a faint: the first that can fight, or with the matchup rule the first that resists `foe`.
function nextIn(B, S) {
    const left = []
    S.fighters.forEach(function (x, i) { if (x.hp > 0) left.push(i) })
    if (!left.length) return -1
    const foeF = S.foe && S.foe.active >= 0 ? cur(S.foe) : null
    if (S.switchMatchup && foeF && foeF.hp > 0) {
        const ty = threat(foeF, B.ctx)
        if (ty) for (const i of left) if (Routes.typeMult([ty], S.fighters[i].types) < 1) return i
    }
    return left[0]
}

function residual(B, S) {
    const f = cur(S)
    if (!f || f.hp <= 0) return
    let n = 0, text = ""
    if (f.status === "brn") { n = Math.floor(f.maxHp / 16); text = " is hurt by its burn!" }
    else if (f.status === "psn") { n = Math.floor(f.maxHp / 8); text = " is hurt by poison!" }
    else if (f.status === "tox") { f.tox++; n = Math.floor(f.maxHp * f.tox / 16); text = " is hurt by poison!" }
    else return
    const d = hurt(f, Math.max(1, n))
    log(B, S, f, "status", { dmg: d }, label(S, f) + text)
    faint(B, S, f)
}
function decide(B) {
    if (!alive(B.a)) B.winner = "b"            // both wiped: b wins
    else if (!alive(B.b)) B.winner = "a"
    return !!B.winner
}
function turn(B) {
    const acts = []
    for (const S of [B.a, B.b]) {
        const f = cur(S)
        const to = wantSwitch(B, S)
        if (to >= 0) acts.push({ S: S, f: f, to: to, prio: 99, spe: 0 })
        else {
            const i = choose(f, cur(S.foe), B.ctx, B.rand)
            const mv = i >= 0 ? moveAt(f, f.moves[i].id, B.ctx) : STRUGGLE
            acts.push({ S: S, f: f, i: i, prio: mv.prio || 0, spe: speed(f) })
        }
    }
    const tie = B.rand() < 0.5
    const x = acts[0], y = acts[1]
    if (y.prio > x.prio || (y.prio === x.prio && (y.spe > x.spe || (y.spe === x.spe && tie)))) acts.reverse()
    acts.forEach(function (act, n) {
        if (B.winner || act.f.hp <= 0 || cur(act.S) !== act.f) return
        if (act.to !== undefined) doSwitch(B, act.S, act.to, true)
        else doMove(B, act.S, act.f, act.i, n === 0)
    })
    if (decide(B)) return
    for (const S of [B.a, B.b]) { residual(B, S); hook(B, "onEnd", { side: S, fighter: cur(S) }); cur(S).flinch = false }
    if (decide(B)) return
    for (const S of [B.a, B.b]) if (cur(S).hp <= 0) doSwitch(B, S, nextIn(B, S), false)
}

function startOf(fighters) {
    return fighters.map(function (f) {
        return { uid: f.uid, species: f.species, name: f.name, level: f.level, shiny: f.shiny, types: f.types,
                 maxHp: f.maxHp, hp: f.hp, status: f.status, moves: f.moves.map(function (m) { return m.id }) }
    })
}
function side(input, id) {
    return { id: id, kind: input.kind || "wild", fighters: JSON.parse(JSON.stringify(input.fighters || [])), active: -1,
             switchBelow: input.switchBelow || 0, switchMatchup: !!input.switchMatchup, foe: null }
}

// Fights side a against side b. See the interface above.
function run(a, b, rand, ctx) {
    const B = { a: side(a, "a"), b: side(b, "b"), turn: 0, log: [], rand: rand, ctx: ctx || {}, faced: [], winner: "" }
    B.a.foe = B.b
    B.b.foe = B.a
    const start = { a: startOf(B.a.fighters), b: startOf(B.b.fighters) }
    B.a.active = nextIn(B, B.a)
    B.b.active = nextIn(B, B.b)
    if (B.a.active < 0 || B.b.active < 0) {
        B.winner = B.a.active < 0 ? "b" : "a"
        return { winner: B.winner, turns: [], start: start, a: B.a.fighters, b: B.b.fighters, by: 0, faced: [] }
    }
    log(B, B.b, cur(B.b), "send", {}, sendText(B.b, cur(B.b)))
    log(B, B.a, cur(B.a), "send", {}, sendText(B.a, cur(B.a)))
    hook(B, "onSwitchIn", { side: B.b, fighter: cur(B.b) })
    hook(B, "onSwitchIn", { side: B.a, fighter: cur(B.a) })
    const max = B.ctx.maxTurns || MAX_TURNS
    while (!B.winner && B.turn < max) { B.turn++; turn(B) }
    if (!B.winner) {
        const total = function (S) {
            let hp = 0, mx = 0
            for (const f of S.fighters) { hp += f.hp; mx += f.maxHp }
            return mx ? hp / mx : 0
        }
        B.winner = total(B.a) > total(B.b) ? "a" : "b"
    }
    return { winner: B.winner, turns: B.log, start: start, a: B.a.fighters, b: B.b.fighters, by: cur(B.a).uid, faced: B.faced }
}

// Puts a fighter's end HP, PP and status back on its member, as shares. In place.
function writeBack(m, f, nowMs) {
    m.hp = f.maxHp > 0 ? f.hp / f.maxHp : 1
    m.moves = (m.moves || []).map(function (x) {
        for (const g of f.moves) if (g.id === x.id) return { id: x.id, pp: g.max > 0 ? g.pp / g.max : 1 }
        return x
    })
    if (f.status) {
        if (f.status !== m.status || f.statusNew) m.statusAt = nowMs
        m.status = f.status
    } else { delete m.status; delete m.statusAt }
    if (f.hp <= 0) m.fainted = true
    m.hpAt = nowMs
}

// Battles need moves.json and learnsets in the dex; without them the old roll stays.
function ready(dex, moves) {
    if (!moves || !Object.keys(moves).length) return false
    for (const k in dex || {}) if (Array.isArray(dex[k].learn)) return true
    return false
}
