import test from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import { lib, plain } from "./load.mjs"

const G = lib("guide")
const fixture = fs.readFileSync(new URL("./fixtures/hyprland-guide.lua", import.meta.url), "utf8")
const parsed = plain(G.parseHyprBinds(fixture))
const group = t => parsed.find(g => g.title === t)
const row = (t, keys) => group(t).rows.find(r => r.keys.join(" ") === keys)

test("prettyKey: modifiers, XF86 names, symbols", () => {
    assert.equal(G.prettyKey("SUPER"), "Super")
    assert.equal(G.prettyKey("SUPER_L"), "Super")
    assert.equal(G.prettyKey("CTRL"), "Ctrl")
    assert.equal(G.prettyKey("XF86AudioRaiseVolume"), "Vol +")
    assert.equal(G.prettyKey("XF86AudioMute"), "Mute")
    assert.equal(G.prettyKey("Minus"), "−")
    assert.equal(G.prettyKey("Page_Down"), "PgDn")
    assert.equal(G.prettyKey("mouse:272"), "Left drag")
    assert.equal(G.prettyKey("mouse_down"), "Wheel ↓")
    assert.equal(G.prettyKey("TAB"), "Tab")
    assert.equal(G.prettyKey("t"), "T")
})

test("comboKeys splits a label; unbound is empty", () => {
    assert.deepEqual(plain(G.comboKeys("Ctrl+slash")), ["Ctrl", "/"])
    assert.deepEqual(plain(G.comboKeys("Ctrl+Shift+Tab")), ["Ctrl", "Shift", "Tab"])
    assert.deepEqual(plain(G.comboKeys("")), [])
})

test("parseHyprBinds: groups follow -- ## headers, Other before the first", () => {
    assert.deepEqual(parsed.map(g => g.title), ["Other", "Apps", "Windows", "Workspaces", "Media"])
    assert.ok(parsed.every(g => g.section === "desktop"))
    assert.deepEqual(plain(group("Other").rows), [{ keys: ["Super", "O"], text: "obsidian" }])
})

test("parseHyprBinds: trailing comment wins; -- inside a string is not a comment", () => {
    assert.equal(row("Apps", "Super L").text, "lock the screen")
    assert.equal(row("Apps", "Super X").text, "echo test")
    assert.equal(row("Apps", "Super V").text, "pkill fuzzel")
    assert.equal(row("Apps", "Super").text, "tap Super: Spotlight")
})

test("parseHyprBinds: readable action without a comment", () => {
    assert.equal(row("Apps", "Super T").text, "terminal")
    assert.equal(row("Apps", "Ctrl Shift Esc").text, "kitty --class")
    assert.equal(row("Apps", "Super Space").text, "spotlight.sh")
    assert.equal(row("Windows", "Super P").text, "window: pin")
    assert.equal(row("Windows", "Super F").text, "window: fullscreen")
    assert.equal(row("Windows", "Super J").text, "layout")
    assert.equal(row("Windows", "Super B").text, "toggle lg bottom")
    assert.equal(row("Windows", "Super Tab").text, "overview")
    assert.equal(row("Windows", "Super K").text, "toggle link")
    assert.equal(row("Windows", "Super Left drag").text, "window: drag")
})

test("parseHyprBinds: loop binds, collapse, skipped lines", () => {
    assert.equal(row("Windows", "Super Arrows").text, "focus")
    const ws = group("Workspaces").rows.filter(r => r.text === "go to workspace")
    assert.deepEqual(plain(ws), [{ keys: ["Super", "1…0"], text: "go to workspace" }])
    assert.ok(!parsed.some(g => g.rows.some(r => r.text === "skipped" || r.text === "commented out")))
    assert.equal(group("Workspaces").rows.filter(r => r.text === "next workspace").length, 2)   // different keys stay
})

test("parseHyprBinds: media keys, flags and hl.bind", () => {
    assert.equal(row("Media", "Vol +").text, "wpctl set-volume")
    assert.equal(row("Media", "Mute").text, "wpctl set-mute")
    assert.equal(row("Media", "Ctrl Super −").text, "playerctl previous")
    assert.equal(row("Media", "Super Shift M").text, "mute")
})

test("parseHyprBinds: empty or junk text gives no groups", () => {
    assert.deepEqual(plain(G.parseHyprBinds("")), [])
    assert.deepEqual(plain(G.parseHyprBinds("local x = 1\n-- ## Empty\n")), [])
})

const manifests = [
    { id: "apps", name: "Applications" },
    { id: "calc", name: "Calculator", prefix: "=" },
    { id: "web", name: "Web", prefix: "!", hint: "Search or enter a URL" },
    { id: "lumen", name: "Lumen", section: "Ask Lumen", prefix: "?", face: true, faceTitle: "Lumen", keywords: [] },
    { id: "power", name: "Power", face: true, faceTitle: "Power", keywords: ["power", "shutdown"] }
]
const appKeys = { next: "Ctrl+N", prev: "Ctrl+P", altRun: "Ctrl+Return", nextTab: "Ctrl+Tab", prevTab: "", guide: "Ctrl+slash" }
const sp = plain(G.spotlightEntries({
    manifests, appKeys, globalKeys: { tap: true, open: "SUPER + Space" },
    shortcuts: [{ keyword: "gh", name: "GitHub", type: "url", target: "https://github.com" }]
}))

test("spotlightEntries: prefixes with hint, section or name", () => {
    const p = sp.find(g => g.title === "Prefixes")
    assert.equal(p.section, "spotlight")
    assert.deepEqual(p.rows, [
        { keys: ["="], text: "Calculator" },
        { keys: ["!"], text: "Search or enter a URL" },
        { keys: ["?"], text: "Ask Lumen" }
    ])
})

test("spotlightEntries: In Spotlight has open keys, fixed keys and bound app keys", () => {
    const s = sp.find(g => g.title === "In Spotlight").rows
    assert.deepEqual(s.slice(0, 2), [
        { keys: ["Super"], text: "Open (tap)" },
        { keys: ["Super", "Space"], text: "Open" }
    ])
    assert.ok(s.some(r => r.keys.join(" ") === "Ctrl /" && r.text === "This guide"))
    assert.ok(s.some(r => r.text === "Next" && r.keys.join(" ") === "Ctrl N"))
    assert.ok(!s.some(r => r.text === "Prev tab"))   // unbound
    const noTap = plain(G.spotlightEntries({ manifests, appKeys, globalKeys: { tap: false, open: "" }, shortcuts: [] }))
    assert.ok(!noTap.find(g => g.title === "In Spotlight").rows.some(r => r.text.startsWith("Open")))
})

test("spotlightEntries: faces by first keyword, then shortcuts", () => {
    const f = sp.find(g => g.title === "Faces & shortcuts").rows
    assert.deepEqual(f, [{ keys: ["power"], text: "Power" }, { keys: ["gh"], text: "GitHub" }])
})

test("assemble drops desktop rows that repeat earlier keys", () => {
    const all = plain(G.assemble(sp.concat(parsed)))
    const apps = all.find(g => g.title === "Apps").rows.map(r => r.keys.join(" "))
    assert.ok(!apps.includes("Super Space") && !apps.includes("Super"))
    assert.ok(apps.includes("Super T"))
})

test("filter: empty is everything, a query ranks and drops", () => {
    const all = plain(G.assemble(sp.concat(parsed)))
    assert.deepEqual(plain(G.filter(all, "")), all)
    const vol = plain(G.filter(all, "vol"))
    assert.deepEqual(vol.map(g => g.title), ["Media"])
    assert.equal(vol[0].rows[0].keys[0], "Vol +")
    const media = plain(G.filter(all, "media"))
    assert.equal(media[0].rows.length, all.find(g => g.title === "Media").rows.length)   // title match keeps all
    assert.deepEqual(plain(G.filter(all, "zzzqqq")), [])
})

test("parseHyprBinds: several files merge groups by title; each file starts under Other", () => {
    const a = '-- ## Apps\nbind("SUPER + T", exec(t))   -- terminal\n'
    const b = 'bind("SUPER + O", exec(o))   -- before any header\n-- ## Apps\nbind("SUPER + W", exec(w))   -- browser\n'
    const g = plain(G.parseHyprBinds([a, b, ""]))
    assert.deepEqual(g.map(x => x.title), ["Apps", "Other"])
    assert.deepEqual(g[0].rows.map(r => r.text), ["terminal", "browser"])
    assert.deepEqual(g[1].rows.map(r => r.text), ["before any header"])
})

test("the real hyprland.lua + binds-shared.lua: shared groups show, every shared bind has its own text", () => {
    const dir = new URL("../../../config/hypr/", import.meta.url)
    const main = fs.readFileSync(new URL("hyprland.lua", dir), "utf8")
    const shared = fs.readFileSync(new URL("binds-shared.lua", dir), "utf8")
    const titles = plain(G.parseHyprBinds([main, shared])).map(x => x.title)
    for (const t of ["Apps", "Session", "Windows", "Workspaces", "Screenshots", "Media"]) assert.ok(titles.includes(t), t)
    const binds = shared.split("\n").filter(l => /^\s*bind\(\s*"/.test(l))
    assert.ok(binds.length > 40)
    for (const l of binds) assert.match(l, /\)\s*--\s*\S/, "no trailing comment: " + l.trim())
})
