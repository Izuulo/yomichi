import { test } from "node:test"
import assert from "node:assert/strict"
import { lib, plain } from "./load.mjs"
const Sc = lib("screens")

const land = (name, x, y, w = 2560, h = 1440) => ({ name, x, y, width: w, height: h })

test("primary: the landscape screen wins over a bigger-looking portrait one", () => {
  assert.equal(Sc.primary([land("B", 2560, 0, 1440, 2560), land("A", 0, 984)]), "A")
})

test("primary: the largest landscape screen (logical area)", () => {
  // a laptop at 1.5x (2256x1504 -> 1504x1003) next to a 1080p monitor
  assert.equal(Sc.primary([land("eDP-1", 0, 0, 1504, 1003), land("HDMI-A-1", 1504, 0, 1920, 1080)]), "HDMI-A-1")
})

test("primary: ties go to the leftmost, then the topmost", () => {
  assert.equal(Sc.primary([land("R", 2560, 0), land("L", 0, 0)]), "L")
  assert.equal(Sc.primary([land("Low", 0, 1440), land("Top", 0, 0)]), "Top")
})

test("primary: only portrait screens -> the first one; none -> empty", () => {
  assert.equal(Sc.primary([land("P1", 0, 0, 1440, 2560), land("P2", 1440, 0, 1440, 2560)]), "P1")
  assert.equal(Sc.primary([]), "")
  assert.equal(Sc.primary(null), "")
})

test("offsets: lowest numbered workspace bound to each monitor, minus one", () => {
  const rules = [
    { workspaceString: "1", monitor: "A" }, { workspaceString: "6", monitor: "B" },
    { workspaceString: "2", monitor: "A" }, { workspaceString: "7", monitor: "B" },
    { workspaceString: "name:peek-side", monitor: "B" }, { workspaceString: "3" }
  ]
  assert.deepStrictEqual(plain(Sc.offsets(rules)), { A: 0, B: 5 })
})

test("offsets: garbage in -> no offsets", () => {
  assert.deepStrictEqual(plain(Sc.offsets(null)), {})
  assert.deepStrictEqual(plain(Sc.offsets([{ workspaceString: "r[1-3]", monitor: "A" }, 4])), {})
})
