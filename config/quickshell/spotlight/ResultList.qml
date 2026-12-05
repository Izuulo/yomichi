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
    model: sp.view.rows

    readonly property int selectedRow: sp.view.rows.findIndex(r => r.kind === "item" && r.index === sp.selected)
    onSelectedRowChanged: if (selectedRow >= 0) positionViewAtIndex(selectedRow, ListView.Contain)

    delegate: Item {
        id: d
        required property var modelData
        readonly property bool isHeader: modelData.kind === "header"
        readonly property var entry: isHeader ? null : list.sp.view.items[modelData.index]
        width: list.width
        height: isHeader ? 28 : 44

        Text {
            visible: d.isHeader
            x: 22
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 5
            text: d.isHeader ? d.modelData.title.toUpperCase() : ""
            font.family: list.api.font
            font.pixelSize: 11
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
            selected: !d.isHeader && d.modelData.index === list.sp.selected
            onClicked: list.sp.activate(d.entry)
            onHovered: list.sp.select(d.modelData.index)
        }
    }
}
