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
//   panel       : { x, w, h } or null; h = 0 draws no panel
// }
// Arc sweep flag 1 = clockwise on screen (y down).

function r2(v) { return Math.round(v * 100) / 100; }
function L(x, y) { return "L " + r2(x) + " " + r2(y) + " "; }
function A(rad, sweep, x, y) { return rad > 0.01 ? "A " + r2(rad) + " " + r2(rad) + " 0 0 " + sweep + " " + r2(x) + " " + r2(y) + " " : L(x, y); }

// Panel x/w kept inside the screen (and the frame's corners), leaving room for the fillets. In pills style the panel
// also stays under its pill (at least as wide, covering it).
function clampPanel(g) {
    var p = g.panel;
    if (!p) return null;
    var w = Math.max(0, p.w), x = p.x;
    if (g.style === "pills" && g.pill) {
        w = Math.max(w, g.pill.w);
        x = Math.max(g.pill.x + g.pill.w - w, Math.min(g.pill.x, x));
    }
    var lo, hi;
    if (g.style === "pills") { lo = 4; hi = g.W - 4 - w; }
    else if (g.frame > 0) { lo = g.frame + g.inner + g.fillet; hi = g.W - g.frame - g.inner - g.fillet - w; }
    else { lo = g.fillet; hi = g.W - g.fillet - w; }
    x = hi < lo ? (g.W - w) / 2 : Math.max(lo, Math.min(hi, x));
    return { x: x, w: w, h: Math.max(0, p.h) };
}

// From a point on the line y = y0 left of the panel to (x + w + fillet, y0), around a panel hanging below y0.
function bump(y0, p, fillet, radius) {
    var rb = Math.min(radius, p.w / 2, p.h / 2);
    var f = Math.max(0, Math.min(fillet, p.h - rb));
    var s = L(p.x - f, y0) + A(f, 1, p.x, y0 + f);
    s += L(p.x, y0 + p.h - rb) + A(rb, 0, p.x + rb, y0 + p.h);
    s += L(p.x + p.w - rb, y0 + p.h) + A(rb, 0, p.x + p.w, y0 + p.h - rb);
    s += L(p.x + p.w, y0 + f) + A(f, 1, p.x + p.w + f, y0);
    return s;
}

function strip(g, p) {
    var hasPanel = p && p.h > 0.5;
    if (g.frame > 0) {
        var x0 = g.frame, y0 = g.barH, x1 = g.W - g.frame, y1 = g.H - g.frame;
        var R = Math.max(0, Math.min(g.inner, (x1 - x0) / 2, (y1 - y0) / 2));
        var s = "M 0 0 " + L(g.W, 0) + L(g.W, g.H) + L(0, g.H) + "Z ";
        s += "M " + r2(x0 + R) + " " + r2(y0) + " ";
        if (hasPanel) s += bump(y0, p, g.fillet, g.radius);
        s += L(x1 - R, y0) + A(R, 1, x1, y0 + R);
        s += L(x1, y1 - R) + A(R, 1, x1 - R, y1);
        s += L(x0 + R, y1) + A(R, 1, x0, y1 - R);
        s += L(x0, y0 + R) + A(R, 1, x0 + R, y0);
        return s + "Z";
    }
    var t = "M 0 0 " + L(0, g.barH);
    if (hasPanel) t += bump(g.barH, p, g.fillet, g.radius);
    return t + L(g.W, g.barH) + L(g.W, 0) + "Z";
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
    var side = function (gap) {
        if (gap < 0.5) return { gap: 0, rt: 0, f: 0 };
        var rt = Math.min(g.radius, gap / 2, h / 2);
        return { gap: gap, rt: rt, f: Math.max(0, Math.min(g.fillet, gap - rt, q.h - q.r)) };
    };
    var Ls = side(q.x - pp.x), Rs = side(pp.x + pp.w - (q.x + q.w));
    var flush = !Ls.gap && !Rs.gap;
    var rb = flush ? Math.min(g.radius, pp.w / 2, h + q.r) : Math.min(g.radius, pp.w / 2, Math.max(0, h - Math.max(Ls.rt, Rs.rt)));
    var s = "M " + r2(q.x + q.r) + " " + r2(q.y) + " ";
    s += L(q.x + q.w - q.r, q.y) + A(q.r, 1, q.x + q.w, q.y + q.r);
    if (Rs.gap) {
        s += L(q.x + q.w, yb - Rs.f) + A(Rs.f, 0, q.x + q.w + Rs.f, yb);
        s += L(pp.x + pp.w - Rs.rt, yb) + A(Rs.rt, 1, pp.x + pp.w, yb + Rs.rt);
    }
    var rbR = Rs.gap || flush ? rb : Math.min(rb, h + q.r);
    s += L(pp.x + pp.w, yb + h - rbR) + A(rbR, 1, pp.x + pp.w - rbR, yb + h);
    var rbL = Ls.gap || flush ? rb : Math.min(rb, h + q.r);
    s += L(pp.x + rbL, yb + h) + A(rbL, 1, pp.x, yb + h - rbL);
    if (Ls.gap) {
        s += L(pp.x, yb + Ls.rt) + A(Ls.rt, 1, pp.x + Ls.rt, yb);
        s += L(q.x - Ls.f, yb) + A(Ls.f, 0, q.x, yb - Ls.f);
    }
    s += L(q.x, q.y + q.r) + A(q.r, 1, q.x + q.r, q.y);
    return s + "Z";
}

function outline(g) {
    var p = clampPanel(g);
    return g.style === "pills" ? pills(g, p) : strip(g, p);
}
