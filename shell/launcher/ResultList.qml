// Section headers + result rows, from sp.view.rows.
import QtQuick

ListView {
    id: list
    required property var sp
    required property var api
    readonly property var c: api.colors
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    topMargin: 6
    bottomMargin: 6
    // A ListModel updated in place, not the JS array: reassigning an array recreates every row (and its
    // icon) on each keystroke, which makes the list twitch. Unchanged rows now stay put.
    model: ListModel { id: rowModel }
    function syncRows() {
        const rows = sp.view.rows
        for (let i = 0; i < rows.length; i++) {
            const r = { kind: rows[i].kind, title: rows[i].title || "", idx: rows[i].kind === "item" ? rows[i].index : -1 }
            if (i < rowModel.count) {
                const o = rowModel.get(i)
                if (o.kind !== r.kind || o.title !== r.title || o.idx !== r.idx) rowModel.set(i, r)
            } else rowModel.append(r)
        }
        if (rowModel.count > rows.length) rowModel.remove(rows.length, rowModel.count - rows.length)
    }
    Component.onCompleted: syncRows()

    readonly property int selectedRow: sp.view.rows.findIndex(r => r.kind === "item" && r.index === sp.selected)
    // Exact content height from the row list (contentHeight is only an estimate for delegates not created yet).
    readonly property real rowsHeight: {
        let h = 0
        for (const r of sp.view.rows) h += r.kind === "header" ? 28 : 44
        return h + topMargin + bottomMargin
    }
    // Keep the highlight on screen; also the section header above it when the row is a section's first.
    function reveal() {
        const i = selectedRow
        if (i < 0) return
        positionViewAtIndex(i, ListView.Contain)
        if (i > 0 && sp.view.rows[i - 1].kind === "header") positionViewAtIndex(i - 1, ListView.Contain)
    }
    onSelectedRowChanged: reveal()
    // A reassigned view resets the model and contentY, even when the selected index stays the same.
    Connections {
        target: list.sp
        function onViewChanged() { list.syncRows(); Qt.callLater(list.reveal) }
    }

    delegate: Item {
        id: d
        required property string kind
        required property string title
        required property int idx
        readonly property bool isHeader: kind === "header"
        readonly property var entry: isHeader ? null : list.sp.view.items[idx]
        width: list.width
        height: isHeader ? 28 : 44

        Text {
            visible: d.isHeader
            x: 22
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 5
            text: d.isHeader ? d.title.toUpperCase() : ""
            font.family: list.api.font
            font.pixelSize: Math.round(11 * list.api.textScale)
            font.letterSpacing: 1
            font.weight: Font.DemiBold
            color: list.c.on_surface_variant
            opacity: 0.7
        }
        ResultRow {
            visible: !d.isHeader
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            entry: d.entry
            api: list.api
            selected: !d.isHeader && d.idx === list.sp.selected
            onClicked: list.sp.activate(d.entry)
            onHovered: list.sp.select(d.idx)
        }
    }
}
