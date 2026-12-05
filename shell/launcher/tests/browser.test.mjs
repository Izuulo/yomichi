import { test } from "node:test"
import assert from "node:assert/strict"
import { lib, plain } from "./load.mjs"
const B = lib("browser")

const cl = (address, cls, ws, hist, extra = {}) => ({ address, class: cls, workspace: { id: ws }, focusHistoryID: hist, mapped: true, hidden: false, ...extra })

test("key: the browser's name from its command", () => {
  assert.equal(B.key("brave"), "brave")
  assert.equal(B.key("firefox --private-window"), "firefox")
  assert.equal(B.key("flatpak run com.brave.Browser"), "brave")
  assert.equal(B.key("/usr/bin/google-chrome-stable"), "chrome")
  assert.equal(B.key("mybrowser"), "mybrowser")
})
test("windowOn: the most recently focused browser window on that workspace", () => {
  const cs = [cl("0xa", "brave-browser", 7, 1), cl("0xb", "kitty", 2, 0), cl("0xc", "brave-browser", 2, 4), cl("0xd", "Brave-browser", 2, 2)]
  assert.equal(B.windowOn(cs, 2, "brave"), "0xd")
  assert.equal(B.windowOn(cs, 7, "brave"), "0xa")
  assert.equal(B.windowOn(cs, 3, "brave"), "")
  assert.equal(B.windowOn([cl("0xe", "brave-browser", 2, 0, { hidden: true })], 2, "brave"), "")
  assert.equal(B.windowOn(null, 2, "brave"), "")
})
test("script: a tab in the window here, after focusing it", () => {
  const s = B.script("brave", "https://github.com/search?q=a&b", "0xd")
  assert.equal(s, "hyprctl dispatch 'hl.dsp.focus({window=\"address:0xd\"})' >/dev/null; brave 'https://github.com/search?q=a&b'")
})
test("script: a new window when the browser isn't on this workspace", () => {
  assert.equal(B.script("brave", "https://github.com", ""), "brave --new-window 'https://github.com'")
  assert.equal(B.script("firefox", "https://x.org", ""), "firefox --new-window 'https://x.org'")
  // A browser we don't know the flag for just gets the URL.
  assert.equal(B.script("mybrowser", "https://x.org", ""), "mybrowser 'https://x.org'")
})
