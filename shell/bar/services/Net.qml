// Network state from Quickshell.Networking (NetworkManager), plus speeds from /proc/net/dev and the IP from `ip`.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

Singleton {
    id: root
    property int detail: 0
    readonly property var devices: Networking.devices.values
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi) || null
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired) || null
    readonly property bool wiredUp: !!(wired && wired.connected)
    readonly property var wifiNet: wifi ? (wifi.networks.values.find(n => n.connected) || null) : null
    readonly property var active: wiredUp ? wired : (wifi && wifi.connected ? wifi : null)
    readonly property string ssid: wifiNet ? wifiNet.name : ""
    readonly property real strength: wifiNet ? wifiNet.signalStrength : 0
    readonly property var networks: wifi ? wifi.networks.values.slice().sort((a, b) =>
        (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength)) : []
    readonly property bool wifiOn: Networking.wifiEnabled
    function setWifi(on) { Networking.wifiEnabled = on }
    function scan(on) { if (wifi) wifi.scannerEnabled = on }

    // the waybar text
    readonly property string label: wiredUp ? String.fromCodePoint(0xF0200) + "\u2002\u2009wired"
                                  : wifiNet ? String.fromCodePoint(0xF05A9) + "\u2002\u2009" + ssid
                                  : String.fromCodePoint(0xF05AA) + "\u2002\u2009offline"
    function bars(s) { return s >= 0.75 ? 0xF0928 : s >= 0.5 ? 0xF0925 : s >= 0.25 ? 0xF0922 : 0xF091F }

    // ---- speed (bytes/s) and IP of the active interface ----
    property real down: 0
    property real up: 0
    property string ip: ""
    property string iface: ""
    property var last: null
    FileView {
        id: netdev
        path: "/proc/net/dev"
        onLoaded: {
            const name = root.active ? root.active.name : ""
            root.iface = name
            const line = text().split("\n").find(l => l.trim().startsWith(name + ":"))
            if (!name || !line) { root.down = root.up = 0; root.last = null; return }
            const f = line.split(":")[1].trim().split(/\s+/).map(Number)
            const now = { t: Date.now(), rx: f[0], tx: f[8], name }
            if (root.last && root.last.name === name) {
                const dt = (now.t - root.last.t) / 1000
                if (dt > 0) { root.down = (now.rx - root.last.rx) / dt; root.up = (now.tx - root.last.tx) / dt }
            }
            root.last = now
        }
    }
    Timer { interval: root.detail > 0 ? 1000 : 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: netdev.reload() }
    Process {
        id: ipq
        stdout: StdioCollector { onStreamFinished: root.ip = text.trim() }
    }
    function queryIp() {
        if (!iface || ipq.running) return
        ipq.command = ["sh", "-c", "ip -4 -o addr show dev \"$1\" 2>/dev/null | awk '{print $4}' | head -1", "sh", iface]
        ipq.running = true
    }
    onIfaceChanged: queryIp()
    onDetailChanged: if (detail > 0) { queryIp(); netdev.reload() }
    Timer { interval: 30000; running: true; repeat: true; onTriggered: root.queryIp() }

    function rate(b) {
        if (b >= 1048576) return (b / 1048576).toFixed(1) + " MB/s"
        if (b >= 1024) return Math.round(b / 1024) + " kB/s"
        return Math.round(b) + " B/s"
    }
    function advanced() { Quickshell.execDetached(["kitty", "-e", "nmtui"]) }
}
