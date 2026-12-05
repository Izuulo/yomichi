// GPU dropdown (nvidia-smi): temperature, load, VRAM, power and fan.
import QtQuick
import Quickshell
import qs.services
import qs.core

Item {
    id: root
    property string screenName: ""
    property string arg: ""
    implicitWidth: 380
    implicitHeight: col.implicitHeight
    Component.onCompleted: Sys.detail++
    Component.onDestruction: Sys.detail--
    readonly property var g: Sys.gpu

    Column {
        id: col
        width: parent.width
        spacing: 8
        Header { width: parent.width; title: "GPU"; subtitle: root.g.name }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 22
            Gauge { width: 96; glyph: 0xF0EE0; value: root.g.load / 100; caption: "Load" }
            Gauge { width: 96; glyph: 0xF050F; value: root.g.temp >= 0 ? root.g.temp / 100 : 0; text: root.g.temp >= 0 ? Math.round(root.g.temp) + "°" : "–"; caption: "Temp"
                    tone: root.g.temp >= 83 ? Config.colors.error : Config.colors.tertiary }
            Gauge { width: 96; glyph: 0xF035B; value: root.g.memTotal > 0 ? root.g.memUsed / root.g.memTotal : 0; caption: root.g.memUsed.toFixed(1) + " GiB"; tone: Config.colors.secondary }
        }
        Row {
            width: parent.width
            spacing: 8
            Repeater {
                model: [ { g: 0xF140B, k: "Power", v: Math.round(root.g.power) + " W" }, { g: 0xF0210, k: "Fan", v: Math.round(root.g.fan) + "%" } ]
                Rectangle {
                    required property var modelData
                    width: (col.width - 8) / 2; height: 48; radius: 16
                    color: Qt.alpha(Config.colors.on_surface, 0.06)
                    Label { x: 14; anchors.verticalCenter: parent.verticalCenter; text: String.fromCodePoint(parent.modelData.g); size: 18; color: Config.colors.primary }
                    Label { x: 42; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData.k; size: 12; font.weight: Font.Normal; color: Config.colors.on_surface_variant }
                    Label { anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } text: parent.modelData.v; size: 14 }
                }
            }
        }
    }
}
