// Notification popups, top right of the ASUS under the bar (only when menubar is the notification server).
// Each fades out after its timeout (5 s default, critical ones stay); click = default action or close, x = close.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.services

PanelWindow {
    id: w
    screen: Quickshell.screens.find(s => s.name === Hypr.main) || null
    visible: Notifs.server && Notifs.popups.length > 0
    color: "transparent"
    anchors { top: true; right: true }
    margins { top: Config.dev ? Config.barHeight + 6 : 6; right: 11 }
    exclusiveZone: 0
    implicitWidth: 380
    implicitHeight: col.implicitHeight + 4
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "menubar-notify"

    Column {
        id: col
        width: parent.width
        spacing: 8
        Repeater {
            model: Notifs.popups
            NotifCard {
                required property var modelData
                width: col.width
                entry: modelData
                popup: true
            }
        }
    }
}
