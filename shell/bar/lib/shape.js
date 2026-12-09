.pragma library
// The bar's glass as one path: the bar strip, the screen frame and the open panel melting out of the bar with concave
// fillets, so they read as one shape (one colour, one alpha, no seams). Returns an SVG path string for a QtQuick
// Shape (PathSvg, OddEvenFill). Pure; tested in tests/shape.test.mjs.
//
// g = {
//   W, H        : the window size
//   barH        : bar height (the bar's bottom edge, where panels hang from)
//   frame       : frame thickness on the left, right and bottom (0 = no frame)
//   inner       : radius of the desktop area's corners inside the frame
//   fillet      : radius of the concave curves where a panel meets the bar (or the pill, in pills style)
//   radius      : the panel's own corner radius
//   style       : "strip" (bar + frame + panel) | "pills" (only the open pill + its panel)
//   pill        : { x, y, w, h, r } the open pill (pills style)
//   drop        : (pills style) the pill keeps its width for this many px below itself before the panel flares out, so the
//                 panel's top corners and fillets sit below the neighbouring pills instead of against them (0 = flare at once)
//   panel       : { x, w, h } or null; h = 0 draws no panel
// }
// Arc sweep flag 1 = clockwise on screen (y down).

function r2(v) { return Math.round(v * 100) / 100; }
function L(x, y) { return "L " + r2(x) + " " + r2(y) + " "; }
function A(rad, sweep, x, y) { return rad > 0.01 ? "A " + r2(rad) + " " + r2(rad) + " 0 0 " + sweep + " " + r2(x) + " " + r2(y) + " " : L(x, y); }

var SNAP = 24;   // a panel this close to where its fillet would touch the frame's corner merges into the frame instead

// Panel x/w kept inside the screen (or the frame). In strip style a panel may sit flush against the frame (or the
// screen edge): then it merges into it. With `g.snap` (the panel's goal, not its animated position) a panel that
// would end up near an edge is moved flush against it, so it doesn't leave a thin sliver of desktop beside it.
// In pills style the panel stays under its pill (at least as wide, covering it).
function clampPanel(g) {
    var p = g.panel;
    if (!p) return null;
    var w = Math.max(0, p.w), x = p.x;
    if (g.style === "pills") {
        if (g.pill) {
            w = Math.max(w, g.pill.w);
            x = Math.max(g.pill.x + g.pill.w - w, Math.min(g.pill.x, x));
        }
        x = g.W - 8 < w ? (g.W - w) / 2 : Math.max(4, Math.min(g.W - 4 - w, x));
        return { x: x, w: w, h: Math.max(0, p.h) };
    }
    var x0 = g.frame > 0 ? g.frame : 0, x1 = g.W - x0;
    if (x1 - x0 < w) return { x: (g.W - w) / 2, w: w, h: Math.max(0, p.h) };
    if (g.snap) {
        var room = (g.frame > 0 ? g.inner : 0) + g.fillet;
        var lo = x0 + room, hi = x1 - room - w;
        if (hi >= lo) x = Math.max(lo, Math.min(hi, x));
        if (x < lo + SNAP) x = x0;
        else if (x > hi - SNAP) x = x1 - w;
    }
    return { x: Math.max(x0, Math.min(x1 - w, x)), w: w, h: Math.max(0, p.h) };
}

// The desktop side of the bar/frame with the panel hanging from the bar, clockwise: the frame's hole (frame on) or
// the bar's bottom edge from left to right (frame off). Each side of the panel gets a concave fillet where it leaves
// the bar; a side flush with the frame (or screen edge) instead turns into the frame with the desktop's own corner.
// Between the two the fillet and corner shrink with the gap, so a panel sliding into the edge morphs smoothly.
function inner(g, p) {
    var fr = g.frame > 0;
    var x0 = fr ? g.frame : 0, y0 = g.barH, x1 = g.W - x0, y1 = g.H - (fr ? g.frame : 0);
    var R = fr ? Math.max(0, Math.min(g.inner, (x1 - x0) / 2, (y1 - y0) / 2)) : 0;
    var s;
    if (!(p && p.h > 0.5)) {
        if (!fr) return "M 0 " + r2(y0) + " " + L(g.W, y0);
        s = "M " + r2(x0 + R) + " " + r2(y0) + " ";
        return s + L(x1 - R, y0) + A(R, 1, x1, y0 + R) + L(x1, y1 - R) + A(R, 1, x1 - R, y1)
                 + L(x0 + R, y1) + A(R, 1, x0, y1 - R) + L(x0, y0 + R) + A(R, 1, x0 + R, y0) + "Z";
    }
    var yb = y0 + p.h;
    var rb = Math.min(g.radius, p.w / 2, p.h / 2);
    var gl = p.x - x0, gr = x1 - (p.x + p.w);
    var SL = gl < 0.5, SR = gr < 0.5;
    var fil = function (gap) { return Math.max(0, Math.min(g.fillet, p.h - rb, gap / 2)); };
    var fL = SL ? 0 : fil(gl), fR = SR ? 0 : fil(gr);
    var RL = SL ? R : Math.max(0, Math.min(R, gl - fL)), RR = SR ? R : Math.max(0, Math.min(R, gr - fR));
    if (SL) s = "M " + r2(x0) + " " + r2(yb + R) + " " + A(R, 1, x0 + R, yb);
    else s = "M " + r2(x0 + RL) + " " + r2(y0) + " " + L(p.x - fL, y0) + A(fL, 1, p.x, y0 + fL)
           + L(p.x, yb - rb) + A(rb, 0, p.x + rb, yb);
    if (SR) s += L(x1 - R, yb) + A(R, 1, x1, yb + R);
    else s += L(p.x + p.w - rb, yb) + A(rb, 0, p.x + p.w, yb - rb) + L(p.x + p.w, y0 + fR)
            + A(fR, 1, p.x + p.w + fR, y0) + L(x1 - RR, y0) + A(RR, 1, x1, y0 + RR);
    if (!fr) return s;
    s += L(x1, y1 - R) + A(R, 1, x1 - R, y1) + L(x0 + R, y1) + A(R, 1, x0, y1 - R);
    s += SL ? L(x0, yb + R) : L(x0, y0 + RL) + A(RL, 1, x0 + RL, y0);
    return s + "Z";
}

function strip(g, p) {
    if (g.frame > 0) return "M 0 0 " + L(g.W, 0) + L(g.W, g.H) + L(0, g.H) + "Z " + inner(g, p);
    return "M 0 0 " + inner(g, p).replace(/^M /, "L ") + L(g.W, 0) + "Z";
}

// The open pill and its panel as one outline. Each side where the panel sticks out past the pill gets a fillet
// (pill side → panel top) and a rounded outer top corner; a side flush with the pill runs straight down. Closed
// (h = 0, w = pill width) it is just the rounded pill.
function pills(g, p) {
    var q = g.pill;
    if (!q) return "";
    var yb = q.y + q.h;
    var h = p ? p.h : 0;
    var pp = p && h > 0.5 ? p : { x: q.x, w: q.w, h: 0 };
    var dr = Math.min(g.drop || 0, h);      // the stem: the pill's width, straight down
    var yp = yb + dr, hb = h - dr;          // where the panel's wide part starts, and its height
    var side = function (gap) {
        if (gap < 0.5) return { gap: 0, rt: 0, f: 0 };
        var rt = Math.min(g.radius, gap / 2, hb / 2);
        return { gap: gap, rt: rt, f: Math.max(0, Math.min(g.fillet, gap - rt, q.h - q.r)) };
    };
    var Ls = side(q.x - pp.x), Rs = side(pp.x + pp.w - (q.x + q.w));
    var flush = !Ls.gap && !Rs.gap;
    var rb = flush ? Math.min(g.radius, pp.w / 2, h + q.r) : Math.min(g.radius, pp.w / 2, Math.max(0, hb - Math.max(Ls.rt, Rs.rt)));
    var s = "M " + r2(q.x + q.r) + " " + r2(q.y) + " ";
    s += L(q.x + q.w - q.r, q.y) + A(q.r, 1, q.x + q.w, q.y + q.r);
    if (Rs.gap) {
        s += L(q.x + q.w, yp - Rs.f) + A(Rs.f, 0, q.x + q.w + Rs.f, yp);
        s += L(pp.x + pp.w - Rs.rt, yp) + A(Rs.rt, 1, pp.x + pp.w, yp + Rs.rt);
    }
    var rbR = Rs.gap || flush ? rb : Math.min(rb, h + q.r);
    s += L(pp.x + pp.w, yb + h - rbR) + A(rbR, 1, pp.x + pp.w - rbR, yb + h);
    var rbL = Ls.gap || flush ? rb : Math.min(rb, h + q.r);
    s += L(pp.x + rbL, yb + h) + A(rbL, 1, pp.x, yb + h - rbL);
    if (Ls.gap) {
        s += L(pp.x, yp + Ls.rt) + A(Ls.rt, 1, pp.x + Ls.rt, yp);
        s += L(q.x - Ls.f, yp) + A(Ls.f, 0, q.x, yp - Ls.f);
    }
    s += L(q.x, q.y + q.r) + A(q.r, 1, q.x + q.r, q.y);
    return s + "Z";
}

function outline(g) {
    var p = clampPanel(g);
    return g.style === "pills" ? pills(g, p) : strip(g, p);
}

// Where the glass meets the desktop, for the hairline: the same as the outline minus the screen edges.
function edge(g) {
    var p = clampPanel(g);
    return g.style === "pills" ? pills(g, p) : inner(g, p);
}
