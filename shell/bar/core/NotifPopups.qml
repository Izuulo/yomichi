// Notification popups, top right of the main screen under the bar (only when menubar is the notification server).
// Each slides in and goes after its timeout (6 s default, paused on hover; critical ones stay); click = default action or close, x = close.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.services

PanelWindow {
    id: w
    screen: Quickshell.screens.find(s => s.name === Hypr.main) || Quickshell.screens[0] || null
    visible: Notifs.shows && Notifs.popups.length > 0
    color: "transparent"
    anchors { top: true; right: true }
    // the window is wider and taller than the cards: the extra is room for their shadows
    // with the screen frame on, the cards keep their gap from the frame rather than from the screen edge
    readonly property bool framed: !!Config.settings.bar && Config.settings.bar.style !== "pills" && Config.settings.bar.frame
    margins { top: Config.dev ? Config.barHeight : 0; right: framed ? 8 : 0 }
    exclusiveZone: 0
    implicitWidth: 14 + 380 + 11
    implicitHeight: 6 + col.implicitHeight + 20
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "menubar-notify"

    Column {
        id: col
        x: 14; y: 6
        width: 380
        spacing: 10
        Repeater {
            // a ScriptModel keeps the cards already showing (their timers, no replayed slide-in) when one arrives
            model: ScriptModel { values: Notifs.popups }
            NotifCard {
                required property var modelData
                width: col.width
                entry: modelData
                popup: true
            }
        }
    }
}
