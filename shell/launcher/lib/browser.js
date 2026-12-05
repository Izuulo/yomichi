.pragma library
// Opening a URL where you are: as a new tab in the browser window on the current workspace, or, if the browser has no
// window there, in a new window (which opens on the current workspace). Without this, Chromium and Firefox put the
// tab in whichever window was used last, often on another workspace, so nothing seemed to happen.
// `clients` is `hyprctl -j clients`; the browser command is settings.web.browser.

const KNOWN = ["brave", "firefox", "librewolf", "floorp", "zen", "chromium", "chrome", "vivaldi", "edge", "opera", "thorium"]
// These take --new-window (Chromium family and Firefox family alike).
const NEW_WINDOW = KNOWN

function quote(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }

// "brave", "flatpak run com.brave.Browser", "/usr/bin/google-chrome-stable" -> "brave", "brave", "chrome".
function key(cmd) {
    const c = String(cmd || "").toLowerCase()
    for (const k of KNOWN) if (c.indexOf(k) >= 0) return k
    const first = c.trim().split(/\s+/)[0] || ""
    return first.split("/").pop()
}

// The address of the browser's most recently focused window on workspace `ws`, or "".
function windowOn(clients, ws, k) {
    let best = null
    for (const c of clients || []) {
        if (!c || !c.mapped || c.hidden || !c.workspace || c.workspace.id !== ws) continue
        if (String(c.class || "").toLowerCase().indexOf(k) < 0) continue
        if (!best || c.focusHistoryID < best.focusHistoryID) best = c
    }
    return best ? best.address : ""
}

// The sh script that opens `url`: focus that window then hand the browser the URL (it goes to the focused window),
// or ask for a new window.
function script(cmd, url, address) {
    const k = key(cmd)
    if (address) return "hyprctl dispatch " + quote('hl.dsp.focus({window="address:' + address + '"})') + " >/dev/null; " + cmd + " " + quote(url)
    return cmd + (NEW_WINDOW.indexOf(k) >= 0 ? " --new-window " : " ") + quote(url)
}
