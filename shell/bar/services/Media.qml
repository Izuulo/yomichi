// MPRIS players. `player` is the one the bar shows: the one you picked in the dropdown while it exists,
// else a playing one (Spotify first), else the first.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: root
    readonly property var players: Mpris.players.values
    property string picked: ""   // dbusName chosen in the dropdown
    readonly property var player: {
        const ps = players
        const p = ps.find(x => x.dbusName === picked)
        if (p) return p
        return ps.find(x => x.isPlaying && x.identity === "Spotify") || ps.find(x => x.isPlaying)
            || ps.find(x => x.identity === "Spotify") || ps[0] || null
    }
    // the bar's waybar-style text: title · artist, trimmed to 28 / 18
    function trim(s, n) { s = s || ""; return s.length > n ? s.slice(0, n - 1) + "…" : s }
    function glyphFor(p) {
        if (!p) return 0xF0386
        const id = (p.identity + " " + (p.desktopEntry || "")).toLowerCase()
        if (id.includes("spotify")) return 0xF1BC
        if (id.includes("brave") || id.includes("firefox") || id.includes("chrom")) return 0xF0AC
        return 0xF0386
    }
    function iconFor(p) { return String.fromCodePoint(glyphFor(p)) }
    function time(s) {
        if (!(s >= 0) || !isFinite(s)) return "0:00"
        s = Math.floor(s)
        const m = Math.floor(s / 60), r = s % 60
        return m + ":" + (r < 10 ? "0" : "") + r
    }
}
