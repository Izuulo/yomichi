// GPU dropdown (nvidia-smi): temperature, load, VRAM, power and fan.
import QtQuick
import Quickshell
import qs.services
import qs.core

Item {
    id: root
    property string screenName: ""
    property string arg: ""
    implicitWidth: 360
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
            spacing: 8
            Stat { width: (col.width - 16) / 3; label: "Temperature"; value: root.g.temp >= 0 ? Math.round(root.g.temp) + "°" : "–"; tint: root.g.temp >= 83 ? Config.colors.error : Config.colors.tertiary }
            Stat { width: (col.width - 16) / 3; label: "Load"; value: Math.round(root.g.load) + "%" }
            Stat { width: (col.width - 16) / 3; label: "Power"; value: Math.round(root.g.power) + " W" }
        }
        Column {
            width: parent.width; spacing: 4
            Item { width: parent.width; height: 16
                Label { x: 2; text: "VRAM"; size: 11 }
                Label { anchors.right: parent.right; text: root.g.memUsed.toFixed(1) + " / " + root.g.memTotal.toFixed(0) + " GiB"; size: 11; color: Config.colors.on_surface_variant } }
            Meter { width: parent.width; height: 8; value: root.g.memTotal > 0 ? root.g.memUsed / root.g.memTotal : 0; fill: Config.colors.tertiary }
        }
        Column {
            width: parent.width; spacing: 4
            Item { width: parent.width; height: 16
                Label { x: 2; text: "Load"; size: 11 }
                Label { anchors.right: parent.right; text: "fan " + Math.round(root.g.fan) + "%"; size: 11; color: Config.colors.on_surface_variant } }
            Meter { width: parent.width; height: 8; value: root.g.load / 100 }
        }
    }
}
