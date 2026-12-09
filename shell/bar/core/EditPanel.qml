// Bar edit mode's panel, centred on the monitor Spotlight was on. A full-width search field on top (it holds the
// keyboard: Esc leaves or cancels a drag, Ctrl+Z undoes); below it, left: the modules not on this monitor's bar and the
// layout pieces (+ or drag onto any bar), right: every bar setting and Done. It opens as just the search field and grows
// down from it, like Spotlight. The whole panel is the drop-to-remove target for a pill dragged off a bar, so it reports
// its rectangle to Edit.
// Styled like a Spotlight face (Config reads Spotlight's font; colours are the shared matugen ones).
import QtQuick
import Quickshell
import qs.services

Item {
    id: panel
    required property string mon
    readonly property var c: Config.colors
    readonly property string key: Edit.key(mon)
    readonly property bool hot: !!Edit.drag && !!Edit.drag.target && Edit.drag.target.kind === "panel"
    // roomy, but never past the window (the settings half scrolls if it gets capped short)
    width: Math.min(880, (QsWindow.window ? QsWindow.window.width : 1920) - 80)
    readonly property real fullHeight: Math.min(620, (QsWindow.window ? QsWindow.window.height : 1080) - 80)
    // the search field alone, then the body grows out below it (the overlay places the panel by fullHeight, so the
    // top edge stays put while it grows)
    property bool expanded: false
    height: expanded ? fullHeight : 68
    Behavior on height { Anim { kind: "spatial" } }
    Timer { id: grow; interval: 30; onTriggered: panel.expanded = true }

    function report() {
        // a hidden panel (another monitor's, or a closed session) only clears its own rectangle
        if (!visible) { if (Edit.panelRect && Edit.panelRect.mon === mon) Edit.setPanel(null); return }
        const p = mapToItem(null, 0, 0)
        Edit.setPanel({ mon: mon, x: p.x, y: p.y, w: width, h: height })
    }
    onXChanged: report()
    onYChanged: report()
    onWidthChanged: report()
    onHeightChanged: report()
    onVisibleChanged: {
        report()
        expanded = false
        if (visible) { search.text = ""; search.forceActiveFocus(); grow.restart() }
    }
    Component.onCompleted: { report(); if (visible) grow.restart() }

    Rectangle {
        anchors.fill: parent
        radius: 18
        color: Qt.alpha(panel.c.surface_container, 0.96)
        border.width: panel.hot ? 2 : 1
        border.color: panel.hot ? panel.c.error : Qt.alpha(panel.c.on_surface, 0.12)
        Behavior on border.color { CAnim {} }
    }
    // eat clicks so they don't reach the overlay's leave-on-click
    MouseArea { anchors.fill: parent }

    Label {
        visible: panel.hot
        anchors.centerIn: parent
        z: 5
        text: "Drop to remove"
        size: 16
        color: panel.c.error
    }

    Item {
        anchors.fill: parent
        clip: true   // the body is cut at the growing bottom edge
        opacity: panel.hot ? 0.25 : 1

        // search
        Rectangle {
            x: 16; y: 16
            width: parent.width - 32; height: 36; radius: 10
            color: Qt.alpha(panel.c.on_surface, 0.06)
            border.width: 1; border.color: Qt.alpha(panel.c.outline, 0.3)
            Label { x: 12; anchors.verticalCenter: parent.verticalCenter; text: "\u{F0349}"; size: 15; color: panel.c.on_surface_variant }
            TextInput {
                id: search
                x: 36; width: parent.width - 48
                anchors.verticalCenter: parent.verticalCenter
                focus: true
                color: panel.c.on_surface
                font.family: Config.font; font.pixelSize: 14
                Label { visible: !search.text; text: "Search modules"; size: 14; color: panel.c.on_surface_variant; opacity: 0.6 }
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Escape) { if (Edit.drag) Edit.cancel(); else Edit.done(); e.accepted = true }
                    else if (e.key === Qt.Key_Z && (e.modifiers & Qt.ControlModifier)) { Edit.undo(); e.accepted = true }
                }
            }
        }

        // the two halves, laid out at full height so growing only uncovers them
        ModuleList {
            id: list
            mon: panel.mon
            query: search.text
            x: 16; y: 64
            width: Math.round((parent.width - 33) * 0.52)
            height: panel.fullHeight - 80
        }
        Rectangle {
            id: divider
            x: list.x + list.width + 8
            y: 64
            width: 1; height: panel.fullHeight - 80
            color: Qt.alpha(panel.c.on_surface, 0.08)
        }
        EditSettings {
            mon: panel.mon
            x: divider.x + 9; y: 64
            width: parent.width - x - 16
            height: panel.fullHeight - 80
        }
    }
}
