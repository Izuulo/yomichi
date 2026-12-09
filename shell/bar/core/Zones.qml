// Invisible strips that keep windows off the bar and the screen frame: the bar's own window covers the whole screen
// and ignores exclusive zones, so these reserve the space instead (top: the bar, left/right/bottom: the frame).
import QtQuick
import Quickshell
import Quickshell.Wayland

Scope {
    id: z
    required property var screen
    required property int top
    required property int frame

    component Zone: PanelWindow {
        property string edge
        property int size
        screen: z.screen
        visible: size > 0
        color: "transparent"
        anchors { top: edge !== "bottom"; bottom: edge !== "top"; left: edge !== "right"; right: edge !== "left" }
        implicitWidth: Math.max(1, size)
        implicitHeight: Math.max(1, size)
        exclusiveZone: size
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "menubar-zone"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    }
    Zone { edge: "top"; size: z.top }
    Zone { edge: "left"; size: z.frame }
    Zone { edge: "right"; size: z.frame }
    Zone { edge: "bottom"; size: z.frame }
}
