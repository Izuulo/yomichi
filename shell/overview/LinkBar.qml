// Workspace pill for a monitor whose desktops don't start at 1 (e.g. 6-10, labelled 1-5), shown only while
// workspaces are UNLINKED (Super+K), so you can see which of its desktops it's on. Same look as the waybar pills.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: bar
    required property var ov
    readonly property var c: ov.colors
    readonly property var mon: Hyprland.monitorFor(screen)
    readonly property int activeId: mon?.activeWorkspace?.id ?? -1
    readonly property int off: ov.offsetFor(screen?.name ?? "")

    visible: ov.unlinked
    color: "transparent"
    anchors { top: true; left: true; right: true }
    implicitHeight: 34
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "linkbar"

    function used(wsId) {
        void Hyprland.toplevels.values.length
        return Hyprland.toplevels.values.some(t => t.workspace && t.workspace.id === wsId)
    }

    Rectangle {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        y: 6
        height: 28
        width: row.implicitWidth + 8
        radius: 10
        color: Qt.alpha(bar.c.surface, 0.62)
        border.width: 1
        border.color: Qt.alpha(bar.c.primary, 0.45)

        Row {
            id: row
            anchors.centerIn: parent
            Repeater {
                model: bar.ov.spaces
                Item {
                    id: btn
                    required property int index
                    readonly property int wsId: bar.off + index + 1
                    readonly property bool active: bar.activeId === wsId
                    readonly property bool empty: !bar.used(wsId)
                    width: 26; height: 28
                    Text {
                        anchors.centerIn: parent
                        // same glyphs as waybar: active / occupied / empty
                        text: btn.active ? "" : btn.empty ? "" : ""
                        color: btn.active || mouse.containsMouse ? bar.c.primary
                             : btn.empty ? Qt.alpha(bar.c.on_surface_variant, 0.45) : bar.c.on_surface_variant
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: bar.ov.hypr('hl.dsp.focus({ workspace = ' + btn.wsId + ' })')
                    }
                }
            }
        }
        // scroll = previous / next desktop on this monitor
        WheelHandler {
            onWheel: ev => {
                const cur = bar.activeId - bar.off
                const n = cur + (ev.angleDelta.y < 0 ? 1 : -1)
                if (n >= 1 && n <= bar.ov.spaces) bar.ov.hypr('hl.dsp.focus({ workspace = ' + (bar.off + n) + ' })')
            }
        }
    }
}
