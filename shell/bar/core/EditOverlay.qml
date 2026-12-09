// Bar edit mode's full-screen layer on one monitor (only while Edit.active): dims the desktop, leaves the bar strip
// to the real bar (input mask), draws the dragged pill and, on a monitor without a bar, an empty drop strip. The one on
// Edit.origin holds the edit panel and the keyboard (its search field has focus; Esc leaves, Ctrl+Z undoes).
// A click on the dim leaves edit mode.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import "../lib/modules.js" as Modules

PanelWindow {
    id: win
    required property var modelData
    screen: modelData
    readonly property string mon: modelData?.name ?? ""
    readonly property bool hasBar: !!Config.bars[mon]
    // false when Edit failed to load (seen after a hot reload), so the overlay can't stay up with nothing able to close it
    readonly property bool editing: typeof Edit !== "undefined" && Edit.active
    readonly property bool isOrigin: editing && Edit.origin === mon
    // the bar strip stays live: under the dev offset and the overview's workspace pill when they are there (see Bar.yOff)
    readonly property real barBottom: hasBar ? (Config.dev ? Config.barHeight * 2 : Config.barHeight) + Hypr.linkBarHeight(mon) : 0

    visible: editing && (!Config.dev || mon === Hypr.main)
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: Config.dev ? "menubar-dev-edit" : "menubar-edit"
    WlrLayershell.keyboardFocus: visible && isOrigin ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: Region {
        x: 0; y: 0; width: win.width; height: win.height
        Region { x: 0; y: 0; width: win.width; height: win.barBottom; intersection: Intersection.Subtract }
    }

    Rectangle {
        y: win.barBottom
        width: parent.width
        height: parent.height - win.barBottom
        color: "black"
        opacity: 0.28
    }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton; onClicked: Edit.done() }

    EditPanel {
        visible: win.isOrigin && win.editing   // toggles on every edit session, so the panel re-registers its rectangle
        mon: win.mon
        anchors.horizontalCenter: parent.horizontalCenter
        // 22 % down, but moved up to fit on a short screen (and never under the bar)
        y: Math.max(win.barBottom + 16, Math.min(Math.round(parent.height * 0.22), parent.height - fullHeight - 40))
    }

    // a monitor without a bar: drop a pill here to give it one
    Rectangle {
        visible: !win.hasBar
        x: 11; y: (Config.dev ? Config.barHeight : 0) + 3
        width: parent.width - 22; height: 28; radius: 10
        readonly property bool hot: !!Edit.drag && !!Edit.drag.target && Edit.drag.target.kind === "new" && Edit.drag.target.mon === win.mon
        color: Qt.alpha(Config.colors.surface, hot ? 0.75 : 0.45)
        border.width: 1.5
        border.color: Qt.alpha(Config.colors.primary, hot ? 0.95 : 0.5)
        Label { anchors.centerIn: parent; text: "Drop here to add a bar"; size: 12; color: Config.colors.on_surface_variant }
    }

    // the pill being dragged, under the pointer, on whichever monitor it is over
    Rectangle {
        readonly property var d: Edit.drag
        readonly property bool here: !!d && d.gx >= win.screen.x && d.gx < win.screen.x + win.width
                                        && d.gy >= win.screen.y && d.gy < win.screen.y + win.height
        visible: here
        z: 20
        width: d ? Math.max(48, d.w) : 0
        height: 28; radius: 10
        x: d ? d.gx - win.screen.x - width / 2 : 0
        y: d ? d.gy - win.screen.y - 14 : 0
        scale: 1.08
        color: Qt.alpha(Config.colors.surface, 0.9)
        border.width: 1
        border.color: Config.colors.primary
        Label {
            anchors.centerIn: parent
            width: parent.width - 12
            horizontalAlignment: Text.AlignHCenter
            size: 12
            text: { const d = Edit.drag; if (!d) return ""; const m = Modules.byId(d.id) || Modules.extra(d.id); return m ? m.name : d.id }
        }
    }

    Item {
        id: keys
        anchors.fill: parent
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Escape) { if (Edit.drag) Edit.cancel(); else Edit.done(); e.accepted = true }
            else if (e.key === Qt.Key_Z && (e.modifiers & Qt.ControlModifier)) { Edit.undo(); e.accepted = true }
        }
    }
}
