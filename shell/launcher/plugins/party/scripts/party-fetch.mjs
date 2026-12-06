#!/usr/bin/env node
// Builds the Pokémon party's data from PokéAPI into ~/.cache/yomichi/pokemon/ ($PARTY_CACHE):
//   dex.json            { "25": { name, types, genus, text, from, captureRate, legendary, mythical,
//                                 stats, evYield, learn, evolves: [{ to, level, how }] } }
//                       stats: base [hp, atk, def, spa, spd, spe]; evYield: { spe: 2 } (only non-zero keys)
//                       learn: [[level, moveId]] level-up moves (level 0 = on evolution)
//   moves.json          { "85": { name, type, cat, power, acc, pp, prio, target, text, meta } } every learnable move
//   sprites/<id>.gif    animated (gen 5, else Showdown); <id>.png when only a still exists
//   shiny/<id>.gif      only for the ids given to --shiny (the party asks when a shiny joins or evolves)
//
//   party-fetch.mjs                 everything missing (dex + all 1025 sprites, ~60 MB, a few minutes)
//   party-fetch.mjs --shiny 25,26   just those shiny sprites
//   party-fetch.mjs --max 151       only the first 151 (trying it out)
//
// A complete dex.json from before catch rates (no `captureRate`), base stats (no `stats`) or learnsets (no `learn`)
// gets its species step again, keeping its types and evolutions (a top-up: ~2050 requests, no chains). The moves step
// then fetches every move in any learnset (~900 requests) into moves.json.
// Resumable: finished files are skipped, partial ones deleted. Progress goes to stdout as "step n/total" lines
// (the party face shows the last one). Exit 0 when done, 1 when something is still missing.
import fs from "node:fs"
import path from "node:path"
import os from "node:os"
import { walkChain, speciesEntry, spriteUrls, idFromUrl, needsTopUp, pokemonStats, learnset, moveEntry } from "./fetchlib.mjs"

const API = "https://pokeapi.co/api/v2"
const TYPES = ["normal", "fighting", "flying", "poison", "ground", "rock", "bug", "ghost", "steel", "fire", "water",
               "grass", "electric", "psychic", "ice", "dragon", "dark", "fairy"]
const CACHE = process.env.PARTY_CACHE || path.join(os.homedir(), ".cache/yomichi/pokemon")
const WORKERS = 8

const args = process.argv.slice(2)
const opt = name => { const i = args.indexOf(name); return i >= 0 ? args[i + 1] : undefined }
const MAX = Number(opt("--max")) || 1025
const SHINY = opt("--shiny")

let failures = 0
const say = line => process.stdout.write(line + "\n")

async function getJson(url) {
  for (let attempt = 0; attempt < 3; attempt++) {
    try {
      const r = await fetch(url, { headers: { "User-Agent": "yomichi-party" }, signal: AbortSignal.timeout(30000) })
      if (r.status === 404) return null
      if (r.ok) return await r.json()
    } catch (e) { /* retried */ }
    await new Promise(res => setTimeout(res, 1000 * (attempt + 1)))
  }
  throw new Error("failed: " + url)
}

function writeAtomic(file, data) {
  fs.mkdirSync(path.dirname(file), { recursive: true })
  const tmp = file + ".tmp" + process.pid
  fs.writeFileSync(tmp, data)
  fs.renameSync(tmp, file)
}

// Runs fn over items, WORKERS at a time, reporting "label n/total" every 25.
async function pool(label, items, fn) {
  let next = 0, done = 0
  const worker = async () => {
    while (next < items.length) {
      const item = items[next++]
      try { await fn(item) } catch (e) { failures++; process.stderr.write(String(e.message || e) + "\n") }
      if (++done % 25 === 0 || done === items.length) say(`${label} ${done}/${items.length}`)
    }
  }
  await Promise.all(Array.from({ length: WORKERS }, worker))
}

// The first URL that answers, saved as <dir>/<id>.gif (or .png for the still fallback).
async function sprite(dir, id, shiny) {
  if (["gif", "png"].some(ext => fs.existsSync(path.join(dir, `${id}.${ext}`)))) return
  for (const url of spriteUrls(id, shiny)) {
    const r = await fetch(url, { signal: AbortSignal.timeout(30000) }).catch(() => null)
    if (!r || !r.ok) continue
    const buf = Buffer.from(await r.arrayBuffer())
    if (buf.length) return writeAtomic(path.join(dir, `${id}.${url.endsWith(".png") ? "png" : "gif"}`), buf)
  }
  throw new Error(`no sprite for ${shiny ? "shiny " : ""}#${id}`)
}

async function buildDex() {
  const dexFile = path.join(CACHE, "dex.json")
  const partDir = path.join(CACHE, "parts")
  const old = fs.existsSync(dexFile) ? JSON.parse(fs.readFileSync(dexFile, "utf8")) : null
  const topUp = !!old && Object.keys(old).length >= MAX
  if (topUp && !needsTopUp(old)) {
    say("dex done")
    return true
  }

  // Types: 18 requests cover every Pokémon (/type/fire lists all the fire ones). A top-up keeps the old ones.
  const types = {}
  if (topUp) for (const id in old) types[id] = (old[id].types || []).map((t, i) => [i + 1, t])
  else await pool("types", TYPES, async t => {
    const j = await getJson(`${API}/type/${t}`)
    for (const p of (j && j.pokemon) || []) {
      const id = idFromUrl(p.pokemon.url)
      if (id >= 1 && id <= MAX) (types[id] ||= []).push([p.slot, t])
    }
  })

  // Species: two requests each (species + /pokemon for base stats), kept in parts/ so a second run skips them (a part
  // from before catch rates or base stats is redone).
  const done = file => {
    try {
      const part = JSON.parse(fs.readFileSync(file, "utf8"))
      return typeof part.captureRate === "number" && Array.isArray(part.stats) && Array.isArray(part.learn)
    } catch (e) { return false }
  }
  const ids = Array.from({ length: MAX }, (_, i) => i + 1)
  await pool("species", ids, async id => {
    const file = path.join(partDir, `species-${id}.json`)
    if (done(file)) return
    const s = await getJson(`${API}/pokemon-species/${id}`)
    if (!s) return
    const entry = speciesEntry(s, (types[id] || []).sort((a, b) => a[0] - b[0]).map(x => x[1]))
    entry.chain = idFromUrl(s.evolution_chain && s.evolution_chain.url)
    const pj = await getJson(`${API}/pokemon/${id}`)
    const st = pokemonStats(pj)
    if (st) Object.assign(entry, st)
    entry.learn = learnset(pj)
    writeAtomic(file, JSON.stringify(entry))
  })

  const dex = {}
  for (const id of ids) {
    const file = path.join(partDir, `species-${id}.json`)
    if (fs.existsSync(file)) dex[id] = JSON.parse(fs.readFileSync(file, "utf8"))
  }

  // A top-up: the new species fields over the old entries, evolutions kept; entries still missing stay as they were.
  if (topUp) {
    for (const id in old) {
      const part = dex[id]
      if (part) delete part.chain
      dex[id] = part && done(path.join(partDir, `species-${id}.json`)) ? { ...old[id], ...part, evolves: old[id].evolves }
                                                                       : old[id]
    }
    writeAtomic(dexFile, JSON.stringify(dex))
    const complete = !needsTopUp(dex)
    say(complete ? `dex topped up, ${Object.keys(dex).length} Pokémon` : "dex top-up incomplete")
    if (complete) fs.rmSync(partDir, { recursive: true, force: true })
    return complete
  }
  // Types again in case the species part was written by an earlier run without them.
  for (const id in dex) if (!dex[id].types.length && types[id]) dex[id].types = types[id].map(x => x[1])

  // Evolution chains: ~540, one per family.
  const chains = [...new Set(Object.values(dex).map(e => e.chain).filter(Boolean))]
  const evolves = {}
  await pool("chains", chains, async c => {
    const file = path.join(partDir, `chain-${c}.json`)
    let walked
    if (fs.existsSync(file)) walked = JSON.parse(fs.readFileSync(file, "utf8"))
    else {
      walked = walkChain(await getJson(`${API}/evolution-chain/${c}`))
      writeAtomic(file, JSON.stringify(walked))
    }
    Object.assign(evolves, walked)
  })

  for (const id in dex) {
    dex[id].evolves = (evolves[id] || []).filter(v => v.to <= MAX)
    delete dex[id].chain
  }
  writeAtomic(dexFile, JSON.stringify(dex))
  say(`dex ${Object.keys(dex).length} Pokémon`)
  const complete = Object.keys(dex).length >= MAX
  if (complete) fs.rmSync(partDir, { recursive: true, force: true })   // only needed to resume
  return complete
}

// Moves: one request per move in any learnset (~900), kept in parts/move-{id}.json until moves.json has them all.
// A move already in moves.json is never fetched again.
async function buildMoves() {
  const dexFile = path.join(CACHE, "dex.json")
  if (!fs.existsSync(dexFile)) return false
  const dex = JSON.parse(fs.readFileSync(dexFile, "utf8"))
  const file = path.join(CACHE, "moves.json")
  const partDir = path.join(CACHE, "parts")
  const ids = [...new Set(Object.values(dex).flatMap(e => (e.learn || []).map(x => x[1])))].sort((a, b) => a - b)
  const old = fs.existsSync(file) ? JSON.parse(fs.readFileSync(file, "utf8")) : {}
  const missing = ids.filter(id => !old[id])
  if (ids.length && !missing.length) { say("moves done"); return true }
  await pool("moves", missing, async id => {
    const part = path.join(partDir, `move-${id}.json`)
    if (fs.existsSync(part)) return
    const e = moveEntry(await getJson(`${API}/move/${id}`))
    if (e) writeAtomic(part, JSON.stringify(e))
  })
  const out = { ...old }
  for (const id of missing) {
    const part = path.join(partDir, `move-${id}.json`)
    if (fs.existsSync(part)) out[id] = JSON.parse(fs.readFileSync(part, "utf8"))
  }
  writeAtomic(file, JSON.stringify(out))
  const complete = ids.length > 0 && ids.every(id => out[id])
  say(complete ? `moves ${Object.keys(out).length}` : "moves incomplete")
  if (complete) for (const id of missing) fs.rmSync(path.join(partDir, `move-${id}.json`), { force: true })
  return complete
}

async function main() {
  fs.mkdirSync(CACHE, { recursive: true })
  if (SHINY) {
    const ids = SHINY.split(",").map(Number).filter(n => n > 0)
    await pool("shiny", ids, id => sprite(path.join(CACHE, "shiny"), id, true))
  } else {
    const complete = await buildDex()
    if (!complete) failures++
    if (!(await buildMoves())) failures++
    const ids = Array.from({ length: MAX }, (_, i) => i + 1)
    await pool("sprites", ids, id => sprite(path.join(CACHE, "sprites"), id, false))
  }
  say(failures ? `done, ${failures} missing (run it again)` : "done")
  process.exit(failures ? 1 : 0)
}

main().catch(e => { process.stderr.write(String(e.stack || e) + "\n"); process.exit(1) })
