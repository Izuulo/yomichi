// Bar edit mode's panel, built to look like Spotlight unfolding (shell/launcher Panel.qml / SearchBar.qml): one rounded
// shape with the search row on top (glyph + plain text field; it holds the keyboard: Esc leaves or cancels a drag,
// Ctrl+Z undoes), a hairline, then the body: the modules not on this monitor's bar and the layout pieces on the left
// (+ or drag onto any bar), every bar setting on the right, and a quiet Undo / Done strip at the foot. It opens as the
// bare search row and grows out of it the way Spotlight's results do. The whole panel is the drop-to-remove target for
// a pill dragged off a bar, so it reports its rectangle to Edit.
import QtQuick
import Quickshell
import qs.services

Rectangle {
    id: panel
    required property string mon
    readonly property var c: Config.colors
    readonly property real ts: Config.spotlightTextScale
    readonly property bool hot: !!Edit.drag && !!Edit.drag.target && Edit.drag.target.kind === "panel"

    // Spotlight's bar height, its bare width, and its width with results + preview; never past the window
    readonly property int barH: 56
    readonly property int footH: 44
    readonly property real fullWidth: Math.min(1060, (QsWindow.window ? QsWindow.window.width : 1920) - 80)
    readonly property real fullHeight: Math.min(620, (QsWindow.window ? QsWindow.window.height : 1080) - 80)
    readonly property int listW: Math.round(fullWidth * 0.38)
    property bool expanded: false
    width: expanded ? fullWidth : Math.min(680, fullWidth)
    height: expanded ? fullHeight : barH
    Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutQuart } }
    Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutQuart } }
    Timer { id: grow; interval: 30; onTriggered: panel.expanded = true }

    radius: 18
    color: Qt.alpha(c.surface, Config.spotlightOpacity)
    border.width: panel.hot ? 2 : 1
    border.color: panel.hot ? c.error : Qt.alpha(c.outline, 0.35)
    Behavior on border.color { CAnim {} }
    clip: true   // the body is cut at the growing edges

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
        opacity: panel.hot ? 0.25 : 1

        // search row: glyph + text field, as Spotlight's SearchBar
        Item {
            width: parent.width; height: panel.barH
            Text {
                id: glyph
                x: 20
                anchors.verticalCenter: parent.verticalCenter
                text: "\u{F0349}"   // magnify
                font.family: Config.font
                font.pixelSize: Math.round(22 * panel.ts)
                color: panel.c.on_surface_variant
            }
            TextInput {
                id: search
                anchors { left: glyph.right; leftMargin: 14; right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
                focus: true
                clip: true
                color: panel.c.on_surface
                selectionColor: panel.c.primary
                selectedTextColor: panel.c.on_primary
                font.family: Config.font
                font.pixelSize: Math.round(22 * panel.ts)
                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    visible: !search.text
                    text: "Search modules"
                    font: search.font
                    color: Qt.alpha(panel.c.on_surface_variant, 0.6)
                }
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Escape) { if (Edit.drag) Edit.cancel(); else Edit.done(); e.accepted = true }
                    else if (e.key === Qt.Key_Z && (e.modifiers & Qt.ControlModifier)) { Edit.undo(); e.accepted = true }
                }
            }
        }
        Rectangle { y: panel.barH; width: parent.width; height: 1; color: Qt.alpha(panel.c.outline, 0.25) }

        // the body, laid out at full size so growing only uncovers it
        ModuleList {
            mon: panel.mon
            query: search.text
            x: 0; y: panel.barH + 1
            width: panel.listW
            height: panel.fullHeight - panel.barH - 1 - panel.footH - 1
        }
        Rectangle {
            x: panel.listW; y: panel.barH + 1
            width: 1; height: panel.fullHeight - panel.barH - 1 - panel.footH - 1
            color: Qt.alpha(panel.c.outline, 0.25)
        }
        EditSettings {
            mon: panel.mon
            x: panel.listW + 1 + 20; y: panel.barH + 1
            width: panel.fullWidth - x - 20
            height: panel.fullHeight - panel.barH - 1 - panel.footH - 1
        }

        // foot strip: Undo / Done, quiet like Spotlight's dock
        Rectangle { y: panel.fullHeight - panel.footH - 1; width: panel.fullWidth; height: 1; color: Qt.alpha(panel.c.outline, 0.25) }
        Item {
            y: panel.fullHeight - panel.footH
            width: panel.fullWidth; height: panel.footH
            Text {
                x: 22; anchors.verticalCenter: parent.verticalCenter
                text: "Drag a module onto a bar, or press +"
                font.family: Config.font
                font.pixelSize: Math.round(12 * panel.ts)
                color: Qt.alpha(panel.c.on_surface_variant, 0.6)
            }
            Row {
                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                spacing: 4
                FootBtn { visible: Edit.undoStack.length > 0; text: "Undo"; onClicked: Edit.undo() }
                FootBtn { text: "Done"; strong: true; onClicked: Edit.done() }
            }
        }
    }

    // a small text button for the foot strip
    component FootBtn: Rectangle {
        id: fb
        property string text
        property bool strong: false
        signal clicked()
        width: fbl.implicitWidth + 20; height: 28; radius: 8
        color: fbp.containsMouse ? Qt.alpha(panel.c.on_surface, 0.08) : "transparent"
        Behavior on color { CAnim {} }
        Text {
            id: fbl
            anchors.centerIn: parent
            text: fb.text
            font.family: Config.font
            font.pixelSize: Math.round(13 * panel.ts)
            font.weight: fb.strong ? Font.DemiBold : Font.Normal
            color: fb.strong ? panel.c.primary : panel.c.on_surface_variant
        }
        Press { id: fbp; hoverScale: 1; pressScale: 0.94; onClicked: fb.clicked() }
    }
}
