// PipeWire: default output/input, the device lists and app streams. Every node whose volume is shown is tracked,
// or its audio properties stay empty.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var nodes: Pipewire.nodes.values
    readonly property var sinks: nodes.filter(n => cls(n) === "Audio/Sink")
    readonly property var sources: nodes.filter(n => cls(n) === "Audio/Source")
    readonly property var streams: nodes.filter(n => cls(n) === "Stream/Output/Audio")
    readonly property var inputs: nodes.filter(n => cls(n) === "Stream/Input/Audio")

    function cls(n) { return n && n.properties ? (n.properties["media.class"] || "") : "" }
    function name(n) {
        if (!n) return ""
        const p = n.properties || {}
        return p["application.name"] || n.nickname || n.description || n.name
    }
    function streamTitle(n) { const p = n && n.properties || {}; return p["media.name"] || "" }
    function appIcon(n) { const p = n && n.properties || {}; return p["application.icon-name"] || (p["application.process.binary"] || "").toLowerCase() || "audio-x-generic" }

    PwObjectTracker { objects: [root.sink, root.source].concat(root.sinks, root.sources, root.streams).filter(x => x) }

    readonly property real volume: sink && sink.audio ? sink.audio.volume : 0
    readonly property bool muted: sink && sink.audio ? sink.audio.muted : false
    readonly property bool headphones: isHeadphones(sink)
    function isHeadphones(n) {
        if (!n) return false
        const p = n.properties || {}
        const s = ((p["device.form-factor"] || "") + " " + (p["device.icon-name"] || "") + " " + (n.description || "") + " " + (n.name || "")).toLowerCase()
        return /head(phone|set)|maxwell|earbud|airpods/.test(s)
    }
    function icon(n, v, m) {
        if (m) return String.fromCodePoint(0xF075F)                         // 󰝟
        if (isHeadphones(n)) return String.fromCodePoint(0xF02CB)           // 󰋋
        return String.fromCodePoint(v < 0.34 ? 0xF057F : v < 0.67 ? 0xF0580 : 0xF057E)
    }
    function setVolume(n, v) { if (n && n.audio) { n.audio.muted = false; n.audio.volume = Math.max(0, Math.min(1.5, v)) } }
    function step(d) { if (sink && sink.audio) setVolume(sink, Math.round((sink.audio.volume + d) * 100) / 100) }
    function toggleMute(n) { if (n && n.audio) n.audio.muted = !n.audio.muted }
    function setDefault(n) {
        if (cls(n) === "Audio/Sink") Pipewire.preferredDefaultAudioSink = n
        else Pipewire.preferredDefaultAudioSource = n
    }
}
