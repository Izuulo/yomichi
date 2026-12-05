// Desktops of this monitor, waybar's glyphs: active/visible , occupied , empty  (dim), urgent .
// Click a dot = go there, scroll = previous/next, right-click = the dropdown. 󰌺 shows while unlinked (click = relink).
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.core

Pill {
    id: p
    padL: 4; padR: 4
    panel: false
    readonly property var mon: Hyprland.monitors.values.find(m => m.name === screenName) || null
    readonly property int activeId: mon && mon.activeWorkspace ? mon.activeWorkspace.id : -1
    readonly property int off: Hypr.offset(screenName)
    function used(id) { void Hyprland.toplevels.values.length; return Hyprland.toplevels.values.some(t => t.workspace && t.workspace.id === id) }
    function urgent(id) { const w = Hyprland.workspaces.values.find(w => w.id === id); return !!(w && w.urgent) }

    onRightClicked: toggle()
    onWheel: dir => {
        const n = activeId - off + dir
        if (n >= 1 && n <= Hypr.spaces) Hypr.focusWorkspace(off + n)
    }

    Row {
        Repeater {
            model: Hypr.spaces
            Item {
                id: dot
                required property int index
                readonly property int wsId: p.off + index + 1
                readonly property bool active: p.activeId === wsId
                readonly property bool empty: !p.used(wsId)
                readonly property bool urg: p.urgent(wsId)
                width: 26; height: 28
                Label {
                    anchors.centerIn: parent
                    text: String.fromCodePoint(dot.urg ? 0xF06A : dot.active ? 0xF111 : dot.empty ? 0xF10C : 0xF192)
                    color: dot.urg ? Config.colors.error : dot.active || m.containsMouse ? Config.colors.primary
                         : dot.empty ? Qt.alpha(Config.colors.on_surface_variant, 0.45) : Config.colors.on_surface_variant
                    Behavior on color { ColorAnimation { duration: 120 } }
                }
                MouseArea {
                    id: m
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ev => ev.button === Qt.RightButton ? p.toggle() : Hypr.focusWorkspace(dot.wsId)
                }
            }
        }
        Item {
            visible: Hypr.unlinked
            width: visible ? 26 : 0; height: 28
            Label {
                anchors.centerIn: parent
                text: String.fromCodePoint(0xF0338)
                color: lm.containsMouse ? Config.colors.primary : Config.colors.on_surface_variant
            }
            MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Hypr.toggleLink() }
        }
    }
}
