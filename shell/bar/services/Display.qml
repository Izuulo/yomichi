// Monitor brightness over DDC/CI (ddcutil, slow: ~0.3 s a call, so reads happen once per dropdown open and writes
// are debounced) and the theme mode (theme-mode mono|wallpaper).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    // [{ connector: "DP-3", bus: 5, name: "XG27ACDNG", value: 0..100, max: 100 }]
    property var monitors: []
    property bool busy: false
    property string themeMode: ""

    function refresh() {
        if (!detect.running) detect.running = true
        if (!tm.running) tm.running = true
    }
    Process {
        id: detect
        // one line per monitor: connector bus model current max
        command: ["sh", "-c", "ddcutil detect --brief 2>/dev/null | awk '/I2C bus/{split($3,a,\"-\"); bus=a[2]} /DRM connector/{c=$3; sub(/card[0-9]+-/,\"\",c)} /Monitor:/{split($2,m,\":\"); print c, bus, m[2]}' | while read c b m; do v=$(ddcutil -b $b getvcp 10 --brief 2>/dev/null | awk '{print $4, $5}'); echo \"$c $b $m $v\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.monitors = text.trim().split("\n").filter(l => l).map(l => {
                    const f = l.split(/\s+/)
                    return { connector: f[0], bus: parseInt(f[1]), name: f[2], value: parseInt(f[3]), max: parseInt(f[4]) || 100 }
                }).filter(m => !isNaN(m.value)).sort((a, b) => (b.connector === Hypr.main) - (a.connector === Hypr.main))
            }
        }
    }
    property var pending: ({})
    function setBrightness(bus, v) {
        pending[bus] = Math.round(v)
        root.monitors = root.monitors.map(m => m.bus === bus ? Object.assign({}, m, { value: Math.round(v) }) : m)
        debounce.restart()
    }
    Timer {
        id: debounce
        interval: 250
        onTriggered: {
            for (const b in root.pending) Quickshell.execDetached(["ddcutil", "-b", String(b), "--noverify", "setvcp", "10", String(root.pending[b])])
            root.pending = {}
        }
    }

    Process {
        id: tm
        command: ["theme-mode", "status"]
        stdout: StdioCollector { onStreamFinished: root.themeMode = text.trim().split(/\s+/)[0] || "" }
    }
    function setTheme(mode) { Quickshell.execDetached(["theme-mode", mode]); themeMode = mode }
}
