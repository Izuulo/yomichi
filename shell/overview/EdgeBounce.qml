// macOS-style "can't go further" bounce for Ctrl+Super+Left/Right at the first/last workspace.
// hyprland.lua calls: qs -c overview ipc call bounce nudge <monitor> <dir>   (dir 1 = Right, -1 = Left)
// Only exists while it runs: a click-through overlay grabs one frame of the monitor, slides that
// snapshot a little and springs it back, then unloads. The real windows never move or resize
// (resizing them via gaps made apps redraw/glitch at the edges).
import QtQuick
import Quickshell
import Quickshell.Wayland

Scope {
    id: eb
    required property var screen
    property int dir: 0
    property bool running: false
    readonly property int distance: 36

    function run(d) {
        if (running) return
        dir = d
        running = true
    }

    LazyLoader {
        active: eb.running

        PanelWindow {
            screen: eb.screen
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "edgebounce"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            color: "transparent"
            mask: Region {}   // never eats clicks

            // the strip revealed at the edge while the snapshot is shifted
            Rectangle { anchors.fill: parent; color: "black"; visible: cap.hasContent }

            ScreencopyView {
                id: cap
                width: parent.width
                height: parent.height
                captureSource: eb.screen
                live: false
                onHasContentChanged: if (hasContent) bounce.start()
            }

            SequentialAnimation {
                id: bounce
                NumberAnimation { target: cap; property: "x"; to: -eb.dir * eb.distance; duration: 110; easing.type: Easing.OutQuad }
                NumberAnimation { target: cap; property: "x"; to: 0; duration: 280; easing.type: Easing.OutCubic }
                ScriptAction { script: eb.running = false }
            }

            // safety net: never leave the overlay up if the capture fails
            Timer { interval: 1500; running: true; onTriggered: eb.running = false }
        }
    }
}
