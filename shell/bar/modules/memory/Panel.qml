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
            IconBtn { glyph: 0xF0128; tip: "Open btop"; onClicked: { Ui.close(); Quickshell.execDetached(["kitty", "-e", "btop"]) } }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 22
            Gauge { width: 96; glyph: 0xF035B; value: Sys.memPct / 100; caption: root.gb(Sys.memUsed); tone: Config.colors.secondary }
            Gauge { width: 96; visible: Sys.swapTotal > 0; glyph: 0xF04B0; value: Sys.swapTotal > 0 ? Sys.swapUsed / Sys.swapTotal : 0; caption: "Swap " + root.gb(Sys.swapUsed); tone: Config.colors.tertiary }
        }
        Section { text: "TOP PROCESSES" }
        ProcList { width: parent.width; procs: Sys.topMem; format: v => v >= 1 ? v.toFixed(1) + " GiB" : Math.round(v * 1024) + " MiB" }
    }
}
