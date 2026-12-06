// Top processes: name and value; hover shows "End" (SIGTERM). `unit` formats the value.
import QtQuick
import qs.services

Column {
    id: pl
    property var procs: []
    property var format: v => v
    spacing: 1
    Repeater {
        model: pl.procs
        ListRow {
            id: r
            required property var modelData
            width: pl.width
            implicitHeight: 32
            icon: modelData.name.toLowerCase()
            title: modelData.name
            clickable: true
            Label { text: pl.format(r.modelData.value); size: 12; color: Config.colors.on_surface_variant; anchors.verticalCenter: parent.verticalCenter }
            IconBtn { visible: r.hovered || hovered2.hovered; width: 24; height: 24; glyph: 0xF0156; danger: true; tip: "End process"
                  HoverHandler { id: hovered2 }
                  onClicked: Sys.kill(r.modelData.pid) }
        }
    }
}
