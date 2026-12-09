// Bar edit mode's panel, centred on the monitor Spotlight was on: search, the modules not on this monitor's bar (+ or
// drag onto any bar), the layout pieces (repeatable), the Bar section and Done. A pill dragged onto it is removed.
// Styled like a Spotlight face (Config reads Spotlight's font; colours are the shared matugen ones).
import QtQuick
import Quickshell
import qs.services
import "../lib/edit.js" as E
import "../lib/modules.js" as Modules

Item {
    id: panel
    required property string mon
    readonly property var c: Config.colors
    readonly property string key: Edit.key(mon)
    readonly property bool hot: !!Edit.drag && !!Edit.drag.target && Edit.drag.target.kind === "panel"
    width: 560
    // grows with its rows (the module list scrolls instead), but never past the screen
    height: Math.min(QsWindow.window ? QsWindow.window.height - 80 : 760, col.implicitHeight + 32)

    // rows: section headers, then modules / layout pieces matching the search
    readonly property string q: search.text.trim().toLowerCase()
    function hit(m) { return !!m && (!q || m.name.toLowerCase().indexOf(q) >= 0 || (m.note || "").toLowerCase().indexOf(q) >= 0) }
    // `rows` is only reassigned when the list really changed, and the scroll position is put back (clamped) after it,
    // so a + doesn't throw the list back to the top
    property var rows: []
    onRowsNextChanged: {
        if (JSON.stringify(rowsNext) === JSON.stringify(rows)) return
        const y = list.contentY
        rows = rowsNext
        Qt.callLater(() => list.contentY = Math.max(0, Math.min(y, list.contentHeight - list.height)))
    }
    readonly property var rowsNext: {
        const mods = E.available(Edit.bars, key).map(id => Modules.byId(id)).filter(hit)
        const extras = Modules.EXTRAS.filter(hit)
        let out = []
        if (mods.length) out = out.concat([{ header: "Modules" }], mods)
        if (extras.length) out = out.concat([{ header: "Layout" }], extras)
        return out
    }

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
    onVisibleChanged: { report(); if (visible) { search.text = ""; search.forceActiveFocus() } }
    Component.onCompleted: { rows = rowsNext; report() }

    Rectangle {
        anchors.fill: parent
        radius: 16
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

    Column {
        id: col
        x: 16; y: 16
        width: parent.width - 32
        spacing: 10
        opacity: panel.hot ? 0.25 : 1

        // search
        Rectangle {
            width: parent.width; height: 36; radius: 10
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

        // modules and layout pieces
        ListView {
            id: list
            width: parent.width
            height: Math.min(contentHeight, 300)
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds   // no overshoot bounce at either end
            model: panel.rows
            delegate: Item {
                id: r
                required property var modelData
                width: list.width
                height: modelData.header ? 28 : 44
                Label {
                    visible: !!r.modelData.header
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 4
                    text: r.modelData.header || ""
                    size: 11; color: panel.c.on_surface_variant
                }
                Rectangle {
                    visible: !r.modelData.header
                    anchors.fill: parent; anchors.topMargin: 2; anchors.bottomMargin: 2
                    radius: 10
                    color: ma.containsMouse ? Qt.alpha(panel.c.on_surface, 0.08) : "transparent"
                    Label {
                        x: 12; anchors.verticalCenter: parent.verticalCenter
                        text: r.modelData.glyph ? String.fromCodePoint(r.modelData.glyph) : "\u{F0C62}"
                        size: 16; color: panel.c.primary
                    }
                    Column {
                        x: 44; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 44 - 48
                        Label { width: parent.width; text: r.modelData.name || ""; size: 13 }
                        Label { width: parent.width; text: r.modelData.note || ""; size: 11; color: panel.c.on_surface_variant; font.weight: Font.Normal }
                    }
                    MouseArea {
                        id: ma
                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        cursorShape: Qt.OpenHandCursor
                        property real px: 0
                        property real py: 0
                        property bool down: false
                        property bool started: false   // this press began an Edit drag (so an Esc cancel is not followed by a new begin)
                        function g(m) {
                            const p = mapToItem(null, m.x, m.y)
                            return { x: panel.QsWindow.window.screen.x + p.x, y: panel.QsWindow.window.screen.y + p.y }
                        }
                        onPressed: m => { down = true; started = false; px = m.x; py = m.y }
                        onPositionChanged: m => {
                            if (!down) return
                            if (started && !Edit.drag) return   // cancelled (Esc): stay out until the button is released
                            const p = g(m)
                            if (!Edit.drag && Math.abs(m.x - px) + Math.abs(m.y - py) > 6) {
                                started = true
                                Edit.begin(r.modelData.id, null, 80, p.x, p.y)
                            } else if (Edit.drag) Edit.track(p.x, p.y)
                        }
                        onReleased: { if (Edit.drag) Edit.finish(); down = false; started = false }
                        onCanceled: { if (started && Edit.drag) Edit.cancel(); down = false; started = false }
                    }
                    Btn {
                        anchors.right: parent.right; anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: 0xF0415   // nf-md-plus
                        onClicked: Edit.plus(r.modelData.id)
                    }
                }
            }
        }

        Rectangle { width: parent.width; height: 1; color: Qt.alpha(panel.c.on_surface, 0.08) }

        // Bar section
        Item {
            width: parent.width; height: 30
            Label { anchors.verticalCenter: parent.verticalCenter; text: "Bar style"; size: 13 }
            Row {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Btn { text: "Glass strip"; checked: Config.settings.bar.style === "strip"; onClicked: Config.set("bar.style", "strip") }
                Btn { text: "Separate pills"; checked: Config.settings.bar.style === "pills"; onClicked: Config.set("bar.style", "pills") }
            }
        }
        Item {
            width: parent.width; height: 30
            // the frame hangs off the strip, so it only exists in that style
            readonly property bool can: Config.settings.bar.style === "strip"
            opacity: can ? 1 : 0.4
            Label { anchors.verticalCenter: parent.verticalCenter; text: "Frame around the screen"; size: 13 }
            Toggle {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                enabled: parent.can
                checked: Config.settings.bar.frame
                onToggled: if (parent.can) Config.set("bar.frame", !Config.settings.bar.frame)
            }
        }
        Item {
            width: parent.width; height: 30
            // separate pills only (the glass strip's pills are flat)
            readonly property bool can: Config.settings.bar.style === "pills"
            opacity: can ? 1 : 0.4
            Label { anchors.verticalCenter: parent.verticalCenter; text: "Outlines around pills"; size: 13 }
            Toggle {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                enabled: parent.can
                checked: Config.settings.bar.outline
                onToggled: if (parent.can) Config.set("bar.outline", !Config.settings.bar.outline)
            }
        }
        Item {
            width: parent.width; height: 30
            Label { anchors.verticalCenter: parent.verticalCenter; text: "Notifications in the bar"; size: 13 }
            Toggle {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                checked: Config.settings.notifications.server
                onToggled: {
                    const on = !Config.settings.notifications.server
                    // only one program can own the notification bus: stop mako first, start it again when switching back
                    Quickshell.execDetached(["sh", "-c", on ? "pkill -x mako; true" : "sleep 1; pgrep -x mako >/dev/null || setsid -f mako"])
                    Config.set("notifications.server", on)
                }
            }
        }
        Item {
            width: parent.width; height: 30
            Label { anchors.verticalCenter: parent.verticalCenter; text: "Wiggle while editing"; size: 13 }
            Toggle {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                checked: Config.settings.edit.wiggle
                onToggled: Config.set("edit.wiggle", !Config.settings.edit.wiggle)
            }
        }
        Row {
            width: parent.width
            spacing: 8
            layoutDirection: Qt.RightToLeft
            Btn { text: "Done"; filled: true; onClicked: Edit.done() }
            Btn { visible: !!Edit.bars[panel.key]; text: "Remove this bar"; onClicked: Edit.removeBar(panel.mon) }
            Btn { visible: Edit.undoStack.length > 0; text: "Undo"; glyph: 0xF054C; onClicked: Edit.undo() }
        }
    }
}
