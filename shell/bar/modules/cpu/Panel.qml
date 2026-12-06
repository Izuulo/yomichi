// CPU dropdown: usage / temperature / clock, a bar per thread, and the busiest processes (1 s average from top).
import QtQuick
import Quickshell
import Quickshell.Io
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
    property string model: ""
    FileView { path: "/proc/cpuinfo"; onLoaded: { const m = text().match(/model name\s*:\s*(.*)/); if (m) root.model = m[1].replace(/\s+\d+-Core Processor/, "").trim() } }

    Column {
        id: col
        width: parent.width
        spacing: 8
        Header {
            width: parent.width; title: "CPU"; subtitle: root.model
            IconBtn { glyph: 0xF0128; tip: "Open btop"; onClicked: { Ui.close(); Quickshell.execDetached(["kitty", "-e", "btop"]) } }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 22
            Gauge { width: 96; glyph: 0xF0EE0; value: Sys.cpu / 100; caption: "Usage" }
            Gauge { width: 96; glyph: 0xF050F; value: Sys.cpuTemp >= 0 ? Sys.cpuTemp / 100 : 0; text: Sys.cpuTemp >= 0 ? Math.round(Sys.cpuTemp) + "°" : "–"; caption: "Temp"
                    tone: Sys.cpuTemp >= 85 ? Config.colors.error : Config.colors.tertiary }
            Gauge { width: 96; glyph: 0xF04C5; value: Sys.cpuMhz / 5700; text: Sys.cpuMhz > 0 ? (Sys.cpuMhz / 1000).toFixed(1) : "–"; caption: "GHz"; tone: Config.colors.secondary }
        }
        // one bar per thread
        Item {
            width: parent.width
            height: 46
            Row {
                anchors.fill: parent
                spacing: 2
                Repeater {
                    model: Sys.cores.length
                    Item {
                        required property int index
                        width: (col.width - (Sys.cores.length - 1) * 2) / Math.max(1, Sys.cores.length)
                        height: 46
                        Rectangle { anchors.fill: parent; radius: 6; color: Qt.alpha(Config.colors.on_surface, 0.08) }
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width; radius: 6
                            height: Math.max(1, parent.height * (Sys.cores[index] || 0) / 100)
                            color: Config.colors.primary
                            Behavior on height { NumberAnimation { duration: 300 } }
                        }
                    }
                }
            }
        }
        Section { text: "TOP PROCESSES" }
        ProcList { width: parent.width; procs: Sys.topCpu; format: v => v.toFixed(0) + "%" }
    }
}
