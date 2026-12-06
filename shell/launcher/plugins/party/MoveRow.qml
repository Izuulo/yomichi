// One known move on the summary's Moves page: type pill, name, category, power, accuracy, PP left / max.
// `mv` is the moves.json entry (null when the data lacks it: the row shows "move #id"), `ppShare` the stored 0–1.
import QtQuick

Rectangle {
    id: row
    property var mv: null
    property int moveId: 0
    property real ppShare: 1
    property bool selected: false
    property bool banned: false                  // the Tactics view greys moves the member won't use
    property var c: ({})
    property string font: ""
    signal clicked()
    readonly property int maxPp: mv ? mv.pp : 0
    readonly property int ppLeft: Math.floor(maxPp * Math.max(0, Math.min(1, ppShare)) + 1e-9)
    readonly property var cats: ({ physical: "Physical", special: "Special", status: "Status" })
    height: 44
    radius: 10
    color: selected ? Qt.alpha(c.primary || "#aec9eb", 0.2) : Qt.alpha(c.surface_container_high || "#272a2f", 0.8)
    border.width: selected ? 1.5 : 0
    border.color: c.primary || "#aec9eb"
    opacity: banned ? 0.45 : 1

    TypePills {
        id: pill
        anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
        types: row.mv ? [row.mv.type] : []
        font: row.font
        size: 10
    }
    Column {
        anchors { left: pill.right; leftMargin: 10; right: pp.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
        Text {
            width: parent.width
            elide: Text.ElideRight
            text: (row.banned ? "⊘ " : "") + (row.mv ? row.mv.name : "move #" + row.moveId)
            font.family: row.font
            font.pixelSize: 13
            font.weight: Font.DemiBold
            color: row.c.on_surface || "#e2e2e9"
        }
        Text {
            width: parent.width
            elide: Text.ElideRight
            text: !row.mv ? "" : (row.cats[row.mv.cat] || row.mv.cat) + (row.mv.power ? " · " + row.mv.power + " power" : "")
                  + " · " + (row.mv.acc ? row.mv.acc + "%" : "never misses")
            font.family: row.font
            font.pixelSize: 10
            color: row.c.on_surface_variant || "#c3c6cf"
        }
    }
    Text {
        id: pp
        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
        text: row.mv ? "PP " + row.ppLeft + " / " + row.maxPp : ""
        font.family: row.font
        font.pixelSize: 12
        font.weight: Font.DemiBold
        color: row.mv && row.ppLeft === 0 ? (row.c.error || "#ffb4ab") : (row.c.on_surface || "#e2e2e9")
    }
    MouseArea { anchors.fill: parent; onClicked: row.clicked() }
}
