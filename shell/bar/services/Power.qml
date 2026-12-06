// Session actions (same commands as Spotlight's Power face) and power profiles (power-profiles-daemon).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME")
    readonly property var actions: [
        { label: "Lock", glyph: 0xF033E, argv: [home + "/.config/hypr/scripts/lock.sh"] },
        { label: "Sleep", glyph: 0xF0904, argv: ["systemctl", "suspend"] },
        { label: "Log out", glyph: 0xF0343, argv: ["hyprctl", "dispatch", "hl.dsp.exit()"] },
        { label: "Restart", glyph: 0xF0709, argv: ["systemctl", "reboot"] },
        { label: "Shut down", glyph: 0xF0425, argv: ["systemctl", "poweroff"] }
    ]
    function run(a) { Quickshell.execDetached(a.argv) }

    property string profile: ""
    property var profiles: []      // e.g. ["performance", "balanced", "power-saver"]
    function refresh() { q.running = true }
    function setProfile(p) { Quickshell.execDetached(["powerprofilesctl", "set", p]); profile = p; again.restart() }
    Timer { id: again; interval: 600; onTriggered: root.refresh() }
    Process {
        id: q
        command: ["sh", "-c", "powerprofilesctl get; powerprofilesctl list | sed -n 's/^[ *]*\\([a-z-]*\\):$/\\1/p'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n").filter(x => x)
                if (!l.length) return
                root.profile = l[0]
                root.profiles = l.slice(1)
            }
        }
    }
    Component.onCompleted: refresh()
}
