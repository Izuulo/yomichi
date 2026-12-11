// Emoji picker: the bare ";" opens this grid, your most used emoji first, then all of them. The bar is its search box
// (typing filters the grid). Arrows move, Enter or a click copies the emoji and closes, Esc folds back.
// ";fire" typed with a word still goes to Provider.qml's list. Data and usage: the provider's entries, api.usageBoost.
import QtQuick
import "../../core"
import "../../lib/emoji.js" as Emoji

FocusScope {
    id: face
    property var api: null
    readonly property var c: api ? api.colors : ({})
    readonly property var prov: api ? api.provider("emoji") : null
    readonly property var entries: prov ? prov.entries : []
    implicitWidth: 680
    implicitHeight: 470

    readonly property string barHint: "Search emoji"
    readonly property var guideKeys: [
        { keys: ["←", "→", "↑", "↓"], text: "Move" }, { keys: ["Enter"], text: "Copy the emoji" },
        { keys: ["Esc"], text: "Back" }
    ]

    readonly property int columns: 10
    property string query: ""
    property int current: 0
    property int usedCount: 0
    property var items: []            // what the grid shows: [{ glyph, name }]

    function rebuild() {
        const q = query.trim()
        if (q) {
            items = Emoji.search(entries, q, 400).map(h => h.entry)
            usedCount = 0
        } else {
            const used = []
            for (const e of entries) {
                const b = api.usageBoost("emoji:" + e.glyph)
                if (b > 0) used.push({ e, b })
            }
            used.sort((a, b) => b.b - a.b)
            const top = used.slice(0, 20).map(x => x.e)
            const seen = new Set(top.map(e => e.glyph))
            usedCount = top.length
            items = top.concat(entries.filter(e => !seen.has(e.glyph)))
        }
        current = 0
        grid.positionViewAtBeginning()
    }
    onEntriesChanged: rebuild()
    Component.onCompleted: rebuild()

    function pick(i) {
        const e = items[i]
        if (!e) return
        api.bumpUsage("emoji:" + e.glyph)
        api.copy(e.glyph)
        api.close()
    }
    function move(d) {
        if (!items.length) return
        current = Math.max(0, Math.min(items.length - 1, current + d))
        grid.positionViewAtIndex(current, GridView.Contain)
    }

    // The bar.
    function barText(text) { query = text; rebuild() }
    function barSubmit(text) { pick(current); return false }
    function barKey(e) {
        const typing = query.trim() !== ""
        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (!e.isAutoRepeat) pick(current); return true }
        if (e.key === Qt.Key_Down) { move(columns); return true }
        if (e.key === Qt.Key_Up) { move(-columns); return true }
        if (e.key === Qt.Key_Right && !typing) { move(1); return true }
        if (e.key === Qt.Key_Left && !typing) { move(-1); return true }
        if (e.key === Qt.Key_Tab) { move(1); return true }
        if (e.key === Qt.Key_Backtab) { move(-1); return true }
        return false
    }

    Text {
        id: head
        x: 22; y: 14
        text: usedCount > 0 ? "Most used first" : query.trim() ? items.length + " found" : "All emoji"
        font.family: api ? api.font : ""
        font.pixelSize: 12
        color: Qt.alpha(c.on_surface, 0.6)
    }

    GridView {
        id: grid
        x: 10; y: 38
        width: parent.width - 20
        height: parent.height - 38 - 64
        cellWidth: width / face.columns
        cellHeight: 56
        clip: true
        model: face.items
        boundsBehavior: Flickable.StopAtBounds

        delegate: Item {
            id: cell
            required property var modelData
            required property int index
            readonly property bool on: index === face.current
            width: grid.cellWidth; height: grid.cellHeight
            Rectangle {
                anchors.centerIn: parent
                width: 48; height: 48; radius: 12
                color: cell.on ? Qt.alpha(c.primary, 0.18)
                     : cell.index < face.usedCount ? Qt.alpha(c.on_surface, 0.07) : "transparent"
                border.width: cell.on ? 2 : 0
                border.color: c.primary
                Text {
                    anchors.centerIn: parent
                    text: cell.modelData.glyph
                    font.family: "Noto Color Emoji"
                    font.pixelSize: 28
                    color: c.on_surface
                }
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onPositionChanged: face.current = cell.index
                onClicked: face.pick(cell.index)
            }
        }
    }

    // The selected emoji's name: the grid alone says nothing about what a symbol is.
    Row {
        x: 22; y: parent.height - 52
        spacing: 12
        Text {
            text: face.items[face.current] ? face.items[face.current].glyph : ""
            font.family: "Noto Color Emoji"; font.pixelSize: 30; color: c.on_surface
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: face.width - 100
            elide: Text.ElideRight
            text: face.items[face.current] ? face.items[face.current].name : "No emoji found"
            font.family: face.api ? face.api.font : ""
            font.pixelSize: 14
            color: c.on_surface
        }
    }
}
