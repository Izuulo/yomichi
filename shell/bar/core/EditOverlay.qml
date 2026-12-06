// Bar edit mode's full-screen layer on one monitor (only while Edit.active): dims the desktop, leaves the bar strip
// to the real bar (input mask), draws the dragged pill and, on a monitor without a bar, an empty drop strip. The one on
// Edit.origin holds the add panel and the keyboard (Esc leaves, Ctrl+Z undoes). A click on the dim leaves edit mode.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

PanelWindow {
    id: win
    required property var modelData
    screen: modelData
    readonly property string mon: modelData.name
    readonly property bool hasBar: !!Config.bars[mon]
    readonly property bool isOrigin: Edit.origin === mon
    readonly property real barBottom: hasBar ? (Config.dev ? Config.barHeight * 2 : Config.barHeight) : 0

    visible: Edit.active && (!Config.dev || mon === Hypr.main)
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

    Item {
        id: keys
        anchors.fill: parent
        focus: win.isOrigin
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Escape) { if (Edit.drag) Edit.cancel(); else Edit.done(); e.accepted = true }
            else if (e.key === Qt.Key_Z && (e.modifiers & Qt.ControlModifier)) { Edit.undo(); e.accepted = true }
        }
    }
}
