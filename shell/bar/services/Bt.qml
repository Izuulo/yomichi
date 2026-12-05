// Bluetooth (BlueZ through Quickshell.Bluetooth).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth

Singleton {
    id: root
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool present: !!adapter
    readonly property bool on: !!(adapter && adapter.enabled)
    readonly property var devices: adapter ? adapter.devices.values.slice().sort((a, b) =>
        (b.connected - a.connected) || (b.paired - a.paired) || (a.name || "").localeCompare(b.name || "")) : []
    readonly property var connected: devices.filter(d => d.connected)
    readonly property var paired: devices.filter(d => d.paired || d.connected)
    readonly property var found: devices.filter(d => !d.paired && !d.connected && d.name && d.name !== d.address.replace(/:/g, "-"))
    // battery of the first connected device that reports one (0..100), or -1
    readonly property int battery: { const d = connected.find(x => x.batteryAvailable); return d ? Math.round(d.battery * 100) : -1 }
    function setOn(v) { if (adapter) adapter.enabled = v }
    function scan(v) { if (adapter && adapter.enabled) adapter.discovering = v }
    function glyph(d) {
        const i = (d && d.icon || "").toLowerCase()
        if (i.includes("headset") || i.includes("headphone") || i.includes("audio")) return 0xF02CB
        if (i.includes("mouse")) return 0xF037D
        if (i.includes("keyboard")) return 0xF030C
        if (i.includes("phone")) return 0xF011C
        if (i.includes("gaming") || i.includes("joystick")) return 0xF0EB5
        return 0xF00AF
    }
    function toggle(d) {
        if (d.connected) d.disconnect()
        else if (d.paired) d.connect()
        else { d.trusted = true; d.pair() }
    }
    // battery-10..100 outline glyphs (0xF007A..0xF0082 for 10..90, 0xF0079 full)
    function battGlyph(v) { const n = Math.round(v * 10); return n >= 10 ? 0xF0079 : n <= 0 ? 0xF008E : 0xF007A + n - 1 }
}
