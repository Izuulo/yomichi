// The leader walking on the desktop (shimeji-style): one transparent layer window on the focused monitor whose only
// input region is the sprite (a click opens Spotlight at `:`), never keyboard focus. Window tops come from
// `hyprctl -j clients` / `monitors` (once a second, and right after Hyprland events that move windows); the rules
// are in walker.js. Owned by Provider.qml (LazyLoader), which turns it off. See
// docs/specs/2026-12-06-party-leader-design.md.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "walker.js" as W

PanelWindow {
    id: win
    property string cache: ""
    property int species: 0
    property bool shiny: false
    signal picked()                              // clicked

    property var mon: null                       // the focused monitor (hyprctl -j monitors)
    property var world: null                     // W.platforms(...)
    property var walker: null
    property real t: 0                           // seconds, for the walking bob
    readonly property string monName: mon ? mon.name : ""

    // integer scales keep the pixel art crisp
    readonly property int k: sprite.naturalHeight > 0 && Math.max(sprite.naturalWidth, sprite.naturalHeight) < 60 ? 2 : 1
    readonly property int spriteW: sprite.naturalWidth > 0 ? sprite.naturalWidth * k : 64
    readonly property int spriteH: sprite.naturalHeight > 0 ? sprite.naturalHeight * k : 64

    screen: {
        const s = Quickshell.screens
        for (let i = 0; i < s.length; i++) if (s[i].name === monName) return s[i]
        return s.length ? s[0] : null
    }
    visible: !!world && !world.fullscreen && !!walker
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "party-leader"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region { item: box }

    // ---- window geometry ----
    Process {
        id: geo
        command: ["sh", "-c", "hyprctl -j clients; printf '\\n\\036\\n'; hyprctl -j monitors"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("\u001e")
                let clients, mons
                try { clients = JSON.parse(parts[0]); mons = JSON.parse(parts[1]) } catch (e) { return }
                const m = mons.find(x => x.focused) || mons[0]
                if (!m) return
                const moved = !win.mon || win.mon.name !== m.name
                win.mon = m
                win.world = W.platforms(clients, m, { spriteH: win.spriteH, half: Math.ceil(win.spriteW / 2) })
                if (moved || !win.walker) win.walker = W.spawn(win.world, Math.random)
            }
        }
    }
    function refresh() { if (!geo.running) geo.running = true }
    Timer { interval: 1000; repeat: true; running: true; triggeredOnStart: true; onTriggered: win.refresh() }
    Timer { id: soon; interval: 60; onTriggered: win.refresh() }
    readonly property var moves: ["openwindow", "closewindow", "movewindow", "movewindowv2", "workspace", "workspacev2",
        "focusedmon", "focusedmonv2", "changefloatingmode", "fullscreen", "activespecial", "activewindowv2"]
    Connections {
        target: Hyprland
        function onRawEvent(ev) { if (win.moves.indexOf(ev.name) >= 0) soon.restart() }
    }

    // ---- the walk ----
    Timer {
        interval: 33; repeat: true; running: win.visible
        property double last: 0
        onRunningChanged: last = 0
        onTriggered: {
            const now = Date.now()
            const dt = last ? (now - last) / 1000 : 0
            last = now
            win.t += dt
            win.walker = W.step(win.walker, win.world, dt, Math.random)
        }
    }

    Item {
        id: box
        readonly property var w: win.walker
        readonly property bool walking: !!w && w.mode === "walk"
        readonly property int dir: !w ? -1 : w.mode === "fall" && w.vx ? (w.vx > 0 ? 1 : -1) : w.dir
        width: win.spriteW; height: win.spriteH
        x: w ? Math.round(w.x - width / 2) : -1000
        y: w ? Math.round(w.y - height) - (walking && Math.floor(win.t * 6) % 2 ? 1 : 0) : -1000
        PokeSprite {
            id: sprite
            anchors.fill: parent
            cache: win.cache
            species: win.species
            shiny: win.shiny
            playing: win.visible
            transform: Scale { origin.x: box.width / 2; xScale: box.dir > 0 ? -1 : 1 }   // the sprites face left
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: win.picked()
        }
    }

    function dump() {
        const w = walker, wd = world
        return {
            monitor: monName, visible: visible, species: species, size: [spriteW, spriteH],
            walker: w ? { mode: w.mode, x: Math.round(w.x), y: Math.round(w.y), on: w.on, dir: w.dir } : null,
            fullscreen: wd ? wd.fullscreen : null,
            platforms: wd ? wd.list.map(p => [p.id, Math.round(p.x1), Math.round(p.x2), Math.round(p.y)]) : []
        }
    }
}
