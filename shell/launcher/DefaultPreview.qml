// Preview for plugins without their own: large icon and title.
import QtQuick

Item {
    id: d
    property var entry: null
    property var api: null
    readonly property var c: api ? api.colors : ({})

    Column {
        anchors.centerIn: parent
        width: parent.width
        spacing: 12
        Image {
            id: big
            anchors.horizontalCenter: parent.horizontalCenter
            width: 96; height: 96
            sourceSize: Qt.size(192, 192)
            asynchronous: false   // NEVER async for image://icon: the icon provider makes a QPixmap, which aborts off the GUI thread (crash)
            source: d.entry && d.entry.icon && d.api ? d.api.icon(d.entry.icon) : ""
            visible: status === Image.Ready
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !big.visible
            text: d.entry && d.entry.glyph ? d.entry.glyph : String.fromCodePoint(0xF0214)
            font.family: d.api ? d.api.monoFont : ""
            font.pixelSize: 64
            color: d.c.on_surface_variant
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: d.entry ? d.entry.title : ""
            font.family: d.api ? d.api.font : ""
            font.pixelSize: 20
            font.weight: Font.DemiBold
            color: d.c.on_surface
        }
    }
}
