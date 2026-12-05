// Memory dropdown: used / total, RAM and swap bars, the biggest processes (resident memory).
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
    function gb(v) { return v.toFixed(1) + " GiB" }

    Column {
        id: col
        width: parent.width
        spacing: 8
        Header {
            width: parent.width; title: "Memory"; subtitle: root.gb(Sys.memUsed) + " of " + root.gb(Sys.memTotal) + " used"
            Btn { text: "btop"; onClicked: { Ui.close(); Quickshell.execDetached(["kitty", "-e", "btop"]) } }
        }
        Column {
            width: parent.width; spacing: 4
            Item { width: parent.width; height: 16
                Label { x: 2; text: "RAM"; size: 11 }
                Label { anchors.right: parent.right; text: Math.round(Sys.memPct) + "%"; size: 11; color: Config.colors.on_surface_variant } }
            Meter { width: parent.width; height: 8; value: Sys.memPct / 100; fill: Config.colors.secondary }
        }
        Column {
            width: parent.width; spacing: 4
            visible: Sys.swapTotal > 0
            Item { width: parent.width; height: 16
                Label { x: 2; text: "Swap"; size: 11 }
                Label { anchors.right: parent.right; text: root.gb(Sys.swapUsed) + " / " + root.gb(Sys.swapTotal); size: 11; color: Config.colors.on_surface_variant } }
            Meter { width: parent.width; height: 8; value: Sys.swapTotal > 0 ? Sys.swapUsed / Sys.swapTotal : 0; fill: Config.colors.tertiary }
        }
        Section { text: "TOP PROCESSES" }
        ProcList { width: parent.width; procs: Sys.topMem; format: v => v >= 1 ? v.toFixed(1) + " GiB" : Math.round(v * 1024) + " MiB" }
    }
}
