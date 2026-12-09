.pragma library
// Monitor facts decided from geometry and from Hyprland, never from connector names, so any monitor setup works.
// Pure functions; screens are { name, x, y, width, height } in logical pixels (Quickshell.screens, rotation applied).

// The "main" screen: the landscape screen with the largest logical area, ties to the leftmost then topmost.
// No landscape screen: the first one. Returns its name, or "" with no screens.
function primary(screens) {
    if (!screens || !screens.length) return "";
    var best = null;
    for (var i = 0; i < screens.length; i++) {
        var s = screens[i];
        if (!s || s.width < s.height) continue;
        if (!best) { best = s; continue; }
        var a = s.width * s.height, b = best.width * best.height;
        if (a > b || (a === b && (s.x < best.x || (s.x === best.x && s.y < best.y)))) best = s;
    }
    return (best || screens[0]).name || "";
}

// `hyprctl workspacerules -j` -> { monitor: offset }: a monitor's desktops are offset+1, offset+2, ...
// offset = the lowest numbered workspace bound to it, minus 1. Monitors without numbered rules are left out (0).
function offsets(rules) {
    var out = {};
    if (!Array.isArray(rules)) return out;
    for (var i = 0; i < rules.length; i++) {
        var r = rules[i];
        if (!r || typeof r.monitor !== "string" || !r.monitor || !/^\d+$/.test(String(r.workspaceString))) continue;
        var off = parseInt(r.workspaceString) - 1;
        if (!(r.monitor in out) || off < out[r.monitor]) out[r.monitor] = off;
    }
    return out;
}
