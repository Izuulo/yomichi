// The edit panel's left half: the modules not on this monitor's bar and the layout pieces that match the panel's search,
// each row with its glyph, name and note, and a + button. Drag a row (anywhere but +) onto any bar to add it there.
import QtQuick
import Quickshell
import qs.services
import "../lib/edit.js" as E
import "../lib/modules.js" as Modules

Item {
    id: root
    required property string mon
    readonly property var c: Config.colors
    readonly property string key: Edit.key(mon)

    // the panel's search text; rows: section headers, then modules / layout pieces matching it
    property string query: ""
    readonly property string q: query.trim().toLowerCase()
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
    Component.onCompleted: rows = rowsNext

    // modules and layout pieces
    ListView {
        id: list
        width: parent.width
        height: parent.height
        topMargin: 4; bottomMargin: 8
        clip: true
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds   // no overshoot bounce at either end
        model: root.rows
        delegate: Item {
            id: r
            required property var modelData
            width: list.width
            height: modelData.header ? 28 : 50
            // section header and row as in Spotlight's result list
            Text {
                visible: !!r.modelData.header
                x: 22
                anchors.bottom: parent.bottom; anchors.bottomMargin: 5
                text: (r.modelData.header || "").toUpperCase()
                font.family: Config.font
                font.pixelSize: Math.round(11 * Config.spotlightTextScale)
                font.letterSpacing: 1
                font.weight: Font.DemiBold
                color: root.c.on_surface_variant
                opacity: 0.7
            }
            Rectangle {
                visible: !r.modelData.header
                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; anchors.topMargin: 1; anchors.bottomMargin: 1
                radius: 10
                color: ma.containsMouse ? Qt.alpha(root.c.on_surface, 0.07) : "transparent"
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
                        return { x: root.QsWindow.window.screen.x + p.x, y: root.QsWindow.window.screen.y + p.y }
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
                Text {
                    x: 12; width: 28
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: r.modelData.glyph ? String.fromCodePoint(r.modelData.glyph) : "\u{F0C62}"
                    font.family: Config.font
                    font.pixelSize: Math.round(20 * Config.spotlightTextScale)
                    color: root.c.on_surface
                }
                Column {
                    x: 52; anchors.verticalCenter: parent.verticalCenter
                    width: plus.x - x - 8
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: r.modelData.name || ""
                        font.family: Config.font; font.pixelSize: Math.round(15 * Config.spotlightTextScale)
                        color: root.c.on_surface
                    }
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: r.modelData.note || ""
                        font.family: Config.font; font.pixelSize: Math.round(12 * Config.spotlightTextScale)
                        color: root.c.on_surface_variant; opacity: 0.8
                    }
                }
                Btn {
                    id: plus
                    anchors.right: parent.right; anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: 0xF0415   // nf-md-plus
                    onClicked: Edit.plus(r.modelData.id)
                }
            }
        }
    }
}
