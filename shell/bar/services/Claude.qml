// Claude Code's rate limits (5 hour + weekly window). Claude Code hands them to its statusline and ari keeps the
// newest copy per session in ~/.local/state/ari/sessions/<id>/usage.json, so the numbers move while a session is open
// and freeze at the last known value otherwise. Polled every 5 s (one `ls` + `cat`).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../lib/claude.js" as C

Singleton {
    id: root
    property real fiveHourUsed: 0       // 0..1
    property real weekUsed: 0
    property real fiveHourResets: 0     // unix seconds, 0 = unknown
    property real weekResets: 0
    property bool hasData: false
    readonly property real nowSec: Math.floor(clock.date.getTime() / 1000)
    readonly property real fiveHour: hasData ? C.current(fiveHourUsed, fiveHourResets, nowSec) : 0
    readonly property real week: hasData ? C.current(weekUsed, weekResets, nowSec) : 0
    function level(v) { return C.level(v) }
    function countdown(resets) { return C.countdown(resets, nowSec) }

    SystemClock { id: clock; precision: SystemClock.Minutes }
    Process {
        id: reader
        command: ["sh", "-c", "f=$(ls -t \"${XDG_STATE_HOME:-$HOME/.local/state}\"/ari/sessions/*/usage.json 2>/dev/null | head -n1); [ -n \"$f\" ] && cat \"$f\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const u = C.parse(text)
                if (!u) return
                root.fiveHourUsed = u.fiveHour; root.fiveHourResets = u.fiveHourResets
                root.weekUsed = u.week; root.weekResets = u.weekResets
                root.hasData = true
            }
        }
    }
    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: reader.running = true }
}
