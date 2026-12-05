import { test } from "node:test"
import assert from "node:assert/strict"
import { lib, plain } from "./load.mjs"
const P = lib("plugins")

test("normalize fills defaults", () => {
  const r = P.normalize("/p/apps", { id: "apps", name: "Applications" })
  assert.equal(r.ok, true)
  assert.deepStrictEqual(plain(r.manifest), { id: "apps", dir: "/p/apps", name: "Applications", section: "Applications",
    prefix: "", keywords: [], order: 50, weight: 1, provider: true, preview: false, face: false, icon: "", glyph: "", faceTitle: "Applications", hint: "" })
})
test("normalize rejects bad ids and long prefixes", () => {
  assert.equal(P.normalize("/p", { id: "Bad Id" }).ok, false)
  assert.equal(P.normalize("/p", { id: "ok", prefix: "==" }).ok, false)
  assert.equal(P.normalize("/p", null).ok, false)
})
test("prefixMap: first claim wins", () => {
  const m = [{ id: "calc", prefix: "=" }, { id: "other", prefix: "=" }, { id: "win", prefix: "@" }, { id: "apps", prefix: "" }]
  assert.deepStrictEqual(plain(P.prefixMap(m)), { "=": "calc", "@": "win" })
})
test("faceResults matches keywords, needs 2+ chars, skips non-faces", () => {
  const ms = [
    P.normalize("/p/power", { id: "power", name: "Power", face: true, provider: false, keywords: ["shutdown", "reboot"], icon: "system-shutdown" }).manifest,
    P.normalize("/p/apps", { id: "apps", keywords: ["shutdown"] }).manifest,
  ]
  const r = P.faceResults(ms, "shut")
  assert.equal(r.length, 1)
  assert.equal(r[0].face, "power")
  assert.equal(r[0].id, "face:power")
  assert.ok(r[0].score >= 0.9)
  assert.equal(P.faceResults(ms, "s").length, 0)
  assert.equal(P.faceResults(ms, "").length, 0)
  assert.equal(P.faceResults(ms, "zzz").length, 0)
})
test("faceResults only offers a face for a real match, not a weak subsequence", () => {
  const ms = [P.normalize("/p/power", { id: "power", name: "Power", face: true, provider: false,
    keywords: ["power", "shutdown", "shut down", "reboot", "restart", "logout", "log out", "poweroff"] }).manifest]
  for (const t of ["pr", "xyz", "pwr"]) assert.equal(P.faceResults(ms, t).length, 0, t)
  for (const t of ["pow", "shut", "reboot", "power", "shutdown", "log o"]) assert.equal(P.faceResults(ms, t).length, 1, t)
})
test("normalize keeps a prefix hint", () =>
  assert.equal(P.normalize("/p/web", { id: "web", prefix: "!", hint: "Search or enter a URL" }).manifest.hint, "Search or enter a URL"))
test("enabledOnly drops disabled plugins, so their prefixes leave the map", () => {
  const ms = [{ id: "calc", prefix: "=" }, { id: "files", prefix: "/" }, { id: "apps", prefix: "" }]
  const live = P.enabledOnly(ms, ["files"])
  assert.deepStrictEqual(plain(live.map(m => m.id)), ["calc", "apps"])
  assert.deepStrictEqual(plain(P.prefixMap(live)), { "=": "calc" })
  assert.equal(P.enabledOnly(ms, undefined).length, 3)
})
