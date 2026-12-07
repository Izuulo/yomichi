import { test } from "node:test"
import assert from "node:assert/strict"
import { lib, plain } from "./load.mjs"
const P = lib("plugins")

test("normalize fills defaults", () => {
  const r = P.normalize("/p/apps", { id: "apps", name: "Applications" })
  assert.equal(r.ok, true)
  assert.deepStrictEqual(plain(r.manifest), { id: "apps", dir: "/p/apps", name: "Applications", section: "Applications",
    prefix: "", keywords: [], order: 50, weight: 1, provider: true, preview: false, face: false, prefixFace: false, bar: false, dock: false, icon: "", glyph: "", faceTitle: "Applications", hint: "", sections: [] })
})
test("normalize keeps a prefix bar", () => {
  assert.equal(P.normalize("/p/party", { id: "party", prefix: ":", bar: true }).manifest.bar, true)
  assert.equal(P.normalize("/p/party", { id: "party", bar: "yes" }).manifest.bar, false)
  assert.equal(P.normalize("/p/party", { id: "party", dock: true }).manifest.dock, true)
  assert.equal(P.normalize("/p/party", { id: "party", dock: "yes" }).manifest.dock, false)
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
test("faceResults: a face's sections show as paths and open the face with their arg", () => {
  const ms = [P.normalize("/p/settings", { id: "settings", name: "Settings", faceTitle: "Spotlight Settings", face: true, provider: false,
    keywords: ["settings"], sections: [
      { title: "Appearance", arg: "appearance", glyph: "A", keywords: ["dim", "blur"] },
      { title: "Appearance/Fonts", arg: "fonts", keywords: ["font", "text size"] },
      { title: "Web", arg: "web", keywords: ["browser"] },
      { title: "", arg: "x" }, "junk"] }).manifest]
  assert.equal(ms[0].sections.length, 3)
  const byTitle = t => Object.fromEntries(P.faceResults(ms, t).map(r => [r.title, r]))
  const a = byTitle("appea")
  assert.ok(a["Settings/Appearance"] && a["Settings/Appearance/Fonts"])
  assert.equal(a["Settings/Appearance"].faceArg, "appearance")
  assert.equal(a["Settings/Appearance"].face, "settings")
  assert.equal(a["Settings/Appearance"].glyph, "A")
  assert.ok(a["Settings/Appearance"].score > a["Settings/Appearance/Fonts"].score)
  assert.deepStrictEqual(Object.keys(byTitle("fonts")), ["Settings/Appearance/Fonts"])
  assert.equal(byTitle("fonts")["Settings/Appearance/Fonts"].faceArg, "fonts")
  assert.ok(byTitle("browser")["Settings/Web"])
  assert.ok(byTitle("settings/we")["Settings/Web"])
  // "settings" lists the face first, then its sections.
  const all = P.faceResults(ms, "settings").sort((x, y) => y.score - x.score)
  assert.equal(all[0].title, "Spotlight Settings")
  assert.equal(all.length, 4)
  assert.equal(P.faceResults(ms, "zz").length, 0)
})

test("prefixFace: typing a bare prefix opens that plugin's face, only when the plugin asks", () => {
  const ms = [P.normalize("/p/t", { id: "tankobon", prefix: "~", face: true, prefixFace: true }).manifest,
              P.normalize("/p/c", { id: "calc", prefix: "=" }).manifest,
              P.normalize("/p/x", { id: "party", prefix: ":", prefixFace: true }).manifest]
  assert.equal(ms[0].prefixFace, true)
  assert.equal(P.prefixFace(ms, "", "~"), "tankobon")
  assert.equal(P.prefixFace(ms, "~f", "~"), "")       // backspacing to the prefix keeps the list
  assert.equal(P.prefixFace(ms, "", "~f"), "")        // pasted text with a term keeps the list
  assert.equal(P.prefixFace(ms, "", "="), "")         // calc didn't ask
  assert.equal(P.prefixFace(ms, "", ":"), "")         // no Face.qml, no face
})
