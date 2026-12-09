import { test } from "node:test"
import assert from "node:assert/strict"
import { lib, plain } from "./load.mjs"
const S = lib("shape")

// Flattens the SVG path (M/L/A/Z only, quarter-ish arcs) into polygons and tests points with the even-odd rule,
// the same fill rule the Shape uses.
function polys(d) {
  const t = d.trim().split(/\s+/)
  const out = []
  let cur = null, x = 0, y = 0, i = 0
  const num = () => Number(t[i++])
  while (i < t.length) {
    const c = t[i++]
    if (c === "M") { cur = []; out.push(cur); x = num(); y = num(); cur.push([x, y]) }
    else if (c === "L") { x = num(); y = num(); cur.push([x, y]) }
    else if (c === "A") {
      const r = num(); num(); num(); num(); const sweep = num(); const nx = num(), ny = num()
      // centre of the circle through both points on the sweep side
      const mx = (x + nx) / 2, my = (y + ny) / 2, dx = nx - x, dy = ny - y, q = Math.hypot(dx, dy)
      const hh = Math.sqrt(Math.max(0, r * r - (q / 2) ** 2))
      const s = sweep ? 1 : -1
      const cx = mx - s * hh * dy / q, cy = my + s * hh * dx / q
      let a0 = Math.atan2(y - cy, x - cx), a1 = Math.atan2(ny - cy, nx - cx)
      if (sweep && a1 < a0) a1 += 2 * Math.PI
      if (!sweep && a1 > a0) a1 -= 2 * Math.PI
      for (let k = 1; k <= 16; k++) { const a = a0 + (a1 - a0) * k / 16; cur.push([cx + r * Math.cos(a), cy + r * Math.sin(a)]) }
      x = nx; y = ny
    } else if (c === "Z") { /* closed */ }
    else throw new Error("unexpected token " + c)
  }
  return out
}
function inside(d, px, py) {
  let n = 0
  for (const p of polys(d))
    for (let i = 0, j = p.length - 1; i < p.length; j = i++) {
      const [xi, yi] = p[i], [xj, yj] = p[j]
      if ((yi > py) !== (yj > py) && px < (xj - xi) * (py - yi) / (yj - yi) + xi) n++
    }
  return n % 2 === 1
}
function wellFormed(d) {
  assert.match(d, /^M /)
  assert.match(d, /Z$/)
  for (const tok of d.split(/\s+/)) if (!/^[MLAZ]$/.test(tok)) assert.ok(Number.isFinite(Number(tok)), "bad number " + tok)
}

const base = { W: 2560, H: 1440, barH: 34, frame: 8, inner: 16, fillet: 14, radius: 18, style: "strip", pill: null, panel: null }
const g = o => Object.assign({}, base, o)

test("strip + frame, closed: bar and frame are filled, the desktop is not", () => {
  const d = S.outline(g({}))
  wellFormed(d)
  assert.ok(inside(d, 1280, 10))        // bar
  assert.ok(inside(d, 4, 700))          // left frame
  assert.ok(inside(d, 2556, 700))       // right frame
  assert.ok(inside(d, 1280, 1436))      // bottom frame
  assert.ok(inside(d, 9, 35))           // the desktop's rounded corner leaves glass in the corner
  assert.ok(!inside(d, 1280, 700))      // desktop
  assert.ok(!inside(d, 30, 50))
})

test("strip + frame, open: the panel hangs from the bar with concave fillets", () => {
  const d = S.outline(g({ panel: { x: 1000, w: 300, h: 200 } }))
  wellFormed(d)
  assert.ok(inside(d, 1150, 34 + 100))
  assert.ok(inside(d, 1001, 34 + 100))
  assert.ok(!inside(d, 1150, 34 + 201))
  assert.ok(!inside(d, 999, 34 + 100))
  assert.ok(inside(d, 997, 35))         // fillet fills the corner next to the panel
  assert.ok(!inside(d, 987, 47))        // but curves away (concave)
  assert.ok(!inside(d, 993, 41))        // a convex bulge would fill this
  assert.ok(inside(d, 1303, 35))
  assert.ok(!inside(d, 1301, 34 + 199)) // rounded bottom corner
})

test("strip without frame: just the bar (+ panel)", () => {
  const d = S.outline(g({ frame: 0 }))
  wellFormed(d)
  assert.ok(inside(d, 1280, 10))
  assert.ok(!inside(d, 4, 700))
  const o = S.outline(g({ frame: 0, panel: { x: 500, w: 200, h: 100 } }))
  assert.ok(inside(d, 600, 20) && inside(o, 600, 100) && !inside(o, 600, 140))
})

test("h = 0 draws no bump", () => {
  assert.equal(S.outline(g({ panel: { x: 1000, w: 300, h: 0 } })), S.outline(g({})))
  assert.equal(S.outline(g({ frame: 0, panel: { x: 1000, w: 300, h: 0 } })), S.outline(g({ frame: 0 })))
})

test("clampPanel keeps the panel inside the frame (or the screen); its goal snaps flush to a near edge", () => {
  assert.equal(S.clampPanel(g({ panel: { x: 0, w: 300, h: 10 } })).x, 8)
  assert.equal(S.clampPanel(g({ panel: { x: 2500, w: 300, h: 10 } })).x, 2560 - 8 - 300)
  assert.equal(S.clampPanel(g({ frame: 0, panel: { x: -50, w: 300, h: 10 } })).x, 0)
  assert.equal(S.clampPanel(g({ panel: { x: 30, w: 300, h: 10 } })).x, 30)            // animating: no snapping
  assert.equal(S.clampPanel(g({ snap: true, panel: { x: 50, w: 300, h: 10 } })).x, 8)   // near the left: flush
  assert.equal(S.clampPanel(g({ snap: true, panel: { x: 2200, w: 300, h: 10 } })).x, 2252)
  assert.equal(S.clampPanel(g({ snap: true, panel: { x: 500, w: 300, h: 10 } })).x, 500)
  assert.equal(S.clampPanel(g({ snap: true, frame: 0, panel: { x: 30, w: 300, h: 10 } })).x, 0)
  assert.equal(S.clampPanel(g({ W: 300, panel: { x: 0, w: 290, h: 10 } })).x, 5)        // too wide: centred
  assert.equal(S.clampPanel(g({})), null)
})

test("a panel flush with the frame merges into it, the desktop corner moves below the panel", () => {
  const d = S.outline(g({ panel: { x: 2252, w: 300, h: 200 } }))
  wellFormed(d)
  assert.ok(inside(d, 2400, 100))       // panel
  assert.ok(inside(d, 2549, 100))       // panel right next to the frame: no gap
  assert.ok(inside(d, 2556, 100))       // frame
  assert.ok(inside(d, 2550, 236))       // concave corner below the panel, at the frame
  assert.ok(!inside(d, 2540, 260))      // desktop
  assert.ok(inside(d, 2249, 35))        // the left side still has its fillet
  assert.ok(!inside(d, 2245, 43))
  const l = S.outline(g({ panel: { x: 8, w: 300, h: 200 } }))
  wellFormed(l)
  assert.ok(inside(l, 10, 100) && inside(l, 10, 236) && !inside(l, 20, 260))
  // halfway into the edge: still well-formed, no sliver wider than the gap
  const m = S.outline(g({ panel: { x: 12, w: 300, h: 200 } }))
  wellFormed(m)
  assert.ok(!inside(m, 10, 150))        // the 4 px gap is desktop
  assert.ok(inside(m, 14, 150))
  wellFormed(S.outline(g({ frame: 0, panel: { x: 0, w: 300, h: 200 } })))
  wellFormed(S.outline(g({ frame: 0, panel: { x: 2260, w: 300, h: 200 } })))
})

test("short or narrow panels clamp their radii (no arc bigger than the panel allows)", () => {
  for (const p of [{ x: 1000, w: 300, h: 3 }, { x: 1000, w: 10, h: 200 }, { x: 1000, w: 2, h: 1 }]) {
    const d = S.outline(g({ panel: p }))
    wellFormed(d)
    const radii = [...d.matchAll(/A (\S+)/g)].map(m => Number(m[1]))
    for (const r of radii.slice(0, 4)) assert.ok(r <= Math.max(p.h, p.w / 2) + 1e-9, `radius ${r} for ${JSON.stringify(p)}`)
  }
})

const pill = { x: 1000, y: 6, w: 80, h: 28, r: 10 }
const gp = o => g(Object.assign({ style: "pills", frame: 0, fillet: 10, pill }, o))

test("pills, closed: the rounded pill alone", () => {
  const d = S.outline(gp({}))
  wellFormed(d)
  assert.ok(inside(d, 1040, 20))
  assert.ok(!inside(d, 1001, 7))        // rounded corner
  assert.ok(!inside(d, 1001, 33))
  assert.ok(!inside(d, 1040, 40))
  assert.equal(S.outline(gp({})), S.outline(gp({ panel: { x: 900, w: 300, h: 0 } })))
})

test("pills, open: pill and panel are one shape with fillets under the pill", () => {
  const d = S.outline(gp({ panel: { x: 900, w: 300, h: 200 } }))
  wellFormed(d)
  assert.ok(inside(d, 1040, 20))        // pill
  assert.ok(inside(d, 1040, 34 + 100))  // panel under it
  assert.ok(inside(d, 910, 34 + 100))
  assert.ok(inside(d, 998, 32))         // left fillet
  assert.ok(inside(d, 1082, 32))        // right fillet
  assert.ok(!inside(d, 993, 27))        // concave, not a bulge
  assert.ok(!inside(d, 990, 20))        // beside the pill, above the panel
  assert.ok(!inside(d, 1100, 10))
})

test("pills, drop: the panel flares out below the neighbouring pills, a stem of pill width above it", () => {
  const d = S.outline(gp({ drop: 12, panel: { x: 900, w: 300, h: 200 } }))
  wellFormed(d)
  assert.ok(inside(d, 1040, 20))         // pill
  assert.ok(inside(d, 1040, 40))         // stem
  assert.ok(!inside(d, 995, 40))         // beside the stem, still desktop
  assert.ok(!inside(d, 960, 36))         // panel's top starts below the pill row (34 + 12 = 46)
  assert.ok(inside(d, 960, 60))          // panel body
  assert.ok(inside(d, 1040, 34 + 100))
  // closed or just opening: no stem longer than the panel itself
  assert.equal(S.outline(gp({ drop: 12 })), S.outline(gp({})))
  wellFormed(S.outline(gp({ drop: 12, panel: { x: 900, w: 300, h: 5 } })))
})

test("pills: the panel is at least as wide as its pill and covers it", () => {
  const c = S.clampPanel(gp({ panel: { x: 1200, w: 40, h: 50 } }))
  assert.deepStrictEqual(plain(c), { x: 1000, w: 80, h: 50 })
  const c2 = S.clampPanel(gp({ panel: { x: 1050, w: 300, h: 50 } }))
  assert.equal(c2.x, 1000)
  wellFormed(S.outline(gp({ panel: { x: 1000, w: 80, h: 2 } })))
  wellFormed(S.outline(gp({ panel: { x: 999, w: 300, h: 2 } })))
})

test("edge: the desktop side only (no screen-edge lines)", () => {
  const withFrame = S.edge(g({ panel: { x: 1000, w: 300, h: 200 } }))
  assert.ok(withFrame.startsWith("M 24 34 L 986 34 A 14"))
  assert.ok(!/L 2560 0/.test(withFrame))
  const noFrame = S.edge(g({ frame: 0 }))
  assert.equal(noFrame.trim(), "M 0 34 L 2560 34")
  assert.equal(S.edge(gp({ panel: { x: 900, w: 300, h: 200 } })), S.outline(gp({ panel: { x: 900, w: 300, h: 200 } })))
})
