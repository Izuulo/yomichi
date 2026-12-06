import { test } from "node:test"
import assert from "node:assert/strict"
import { lib, plain } from "./load.mjs"
const S = lib("settings")

const D = () => plain(S.defaults())

const KB = {
  global: { tap: true, open: "SUPER + Space" },
  app: { next: "Ctrl+N", prev: "Ctrl+P", altRun: "Ctrl+Return", nextTab: "Ctrl+Tab", prevTab: "Ctrl+Shift+Tab", guide: "Ctrl+slash" },
}
test("defaults", () => {
  assert.deepStrictEqual(D(), {
    appearance: { dim: 0.35, blur: false, panelOpacity: 0.86, position: "upper", font: "", textSize: 1 },
    web: { browser: "brave", engine: "https://search.brave.com/search?q={query}" },
    plugins: { disabled: [] },
    shortcuts: [],
    keybinds: KB,
  })
})
test("normalize: missing or garbage input gives the defaults", () => {
  for (const x of [undefined, null, 3, "x", [], {}, { appearance: 5, web: [], plugins: "no", shortcuts: {}, keybinds: 7 },
                   { keybinds: { global: [], app: "x" } }])
    assert.deepStrictEqual(plain(S.normalize(x)), D(), JSON.stringify(x))
})
test("normalize: keybinds are cleaned and spelled one way", () => {
  const k = plain(S.normalize({ keybinds: {
    global: { tap: "no", open: "super+alt+k" },
    app: { next: "alt+j", prev: "J", altRun: "", nextTab: "Alt+J", prevTab: "ctrl + shift + tab", guide: "alt + slash" },
  } }).keybinds)
  assert.deepStrictEqual(k, {
    global: { tap: true, open: "SUPER + ALT + K" },
    // prev "J" has no Ctrl/Alt -> default; altRun "" stays unbound; nextTab repeats next -> unbound
    app: { next: "Alt+J", prev: "Ctrl+P", altRun: "", nextTab: "", prevTab: "Ctrl+Shift+Tab", guide: "Alt+slash" },
  })
})
test("normalize: the global key can be off, a bad one falls back", () => {
  assert.deepStrictEqual(plain(S.normalize({ keybinds: { global: { tap: false, open: "" } } }).keybinds.global),
    { tap: false, open: "" })
  assert.equal(S.normalize({ keybinds: { global: { open: "Space" } } }).keybinds.global.open, "SUPER + Space")
  assert.equal(S.normalize({ keybinds: { global: { open: 4 } } }).keybinds.global.open, "SUPER + Space")
})
test("normalize: numbers are clamped, wrong types fall back", () => {
  const a = plain(S.normalize({ appearance: { dim: 2, panelOpacity: 0.1, blur: "yes", position: "left" } })).appearance
  assert.deepStrictEqual(a, { dim: 0.9, blur: false, panelOpacity: 0.3, position: "upper", font: "", textSize: 1 })
  const b = plain(S.normalize({ appearance: { dim: -1, panelOpacity: 7, blur: true, position: "center" } })).appearance
  assert.deepStrictEqual(b, { dim: 0, blur: true, panelOpacity: 1, position: "center", font: "", textSize: 1 })
  assert.equal(S.normalize({ appearance: { dim: "0.5" } }).appearance.dim, 0.35)
  assert.equal(S.normalize({ appearance: { dim: NaN } }).appearance.dim, 0.35)
})
test("normalize: font and text size", () => {
  const a = S.normalize({ appearance: { font: "  Inter ", textSize: 1.1 } }).appearance
  assert.equal(a.font, "Inter")
  assert.equal(a.textSize, 1.1)
  assert.equal(S.normalize({ appearance: { font: 5, textSize: 9 } }).appearance.font, "")
  assert.equal(S.normalize({ appearance: { textSize: 9 } }).appearance.textSize, 1.3)
  assert.equal(S.normalize({ appearance: { textSize: 0.1 } }).appearance.textSize, 0.85)
  assert.equal(S.normalize({ appearance: { textSize: "big" } }).appearance.textSize, 1)
})
test("normalize: web", () => {
  const w = plain(S.normalize({ web: { browser: "  firefox ", engine: "https://kagi.com/search?q={query}" } }).web)
  assert.deepStrictEqual(w, { browser: "firefox", engine: "https://kagi.com/search?q={query}" })
  const bad = plain(S.normalize({ web: { browser: "", engine: "https://kagi.com/" } }).web)
  assert.deepStrictEqual(bad, D().web)
})
test("normalize: disabled plugins, never settings, no duplicates", () => {
  const p = S.normalize({ plugins: { disabled: ["files", "settings", "files", 3, "", "web"] } }).plugins
  assert.deepStrictEqual(plain(p.disabled), ["files", "web"])
})
test("normalize: shortcuts are cleaned, invalid dropped, first keyword wins", () => {
  const sc = plain(S.normalize({ shortcuts: [
    { keyword: "GH", name: "GitHub", type: "url", target: "https://github.com", search: "https://github.com/search?q={query}" },
    { keyword: "gh", name: "dupe", type: "url", target: "https://x.com" },
    { keyword: "ff", type: "app", target: "firefox.desktop", search: "ignored {query}" },
    { keyword: "yt", type: "url", target: "https://youtube.com", search: "no placeholder" },
    { keyword: "bad key", type: "url", target: "x" },
    { keyword: "x", type: "nope", target: "x" },
    { keyword: "y", type: "command" },
    { keyword: "constructor", type: "command", target: "true" },
    "junk", null,
  ] }).shortcuts)
  assert.deepStrictEqual(sc, [
    { keyword: "gh", name: "GitHub", type: "url", target: "https://github.com", search: "https://github.com/search?q={query}" },
    { keyword: "ff", name: "ff", type: "app", target: "firefox.desktop" },
    { keyword: "yt", name: "yt", type: "url", target: "https://youtube.com" },
    { keyword: "constructor", name: "constructor", type: "command", target: "true" },
  ])
})
test("validateShortcut reports each problem", () => {
  const ok = { keyword: "gh", type: "url", target: "https://github.com", search: "" }
  assert.deepStrictEqual(plain(S.validateShortcut(ok, [])), { ok: true, errors: [] })
  const errs = e => plain(S.validateShortcut(Object.assign({}, ok, e), [{ keyword: "yt" }])).errors
  assert.match(errs({ keyword: "" })[0], /empty/)
  assert.match(errs({ keyword: "a b" })[0], /letters/)
  assert.match(errs({ keyword: "YT" })[0], /already/)
  assert.match(errs({ type: "x" })[0], /Type/)
  assert.match(errs({ target: " " })[0], /Target/)
  assert.match(errs({ search: "https://x" })[0], /\{query\}/)
  assert.equal(S.validateShortcut(ok, [{ keyword: "gh" }]).ok, false)
})
test("engineName: preset names, else the host", () => {
  assert.equal(S.engineName("https://duckduckgo.com/?q={query}"), "DuckDuckGo")
  assert.equal(S.engineName("https://search.example.org/s?q={query}"), "search.example.org")
  assert.equal(S.engineName("nonsense"), "the web")
})
test("normalize: the guide key loses a clash with an earlier action", () => {
  const a = plain(S.normalize({ keybinds: { app: { next: "Ctrl+slash" } } }).keybinds.app)
  assert.equal(a.next, "Ctrl+slash")
  assert.equal(a.guide, "")
})
