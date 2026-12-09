// Claude dropdown: the two rate-limit windows as bigger rings with the percentage and when each one resets.
import QtQuick
import qs.services
import qs.core

Item {
    id: root
    property string screenName: ""
    property string arg: ""
    implicitWidth: 300
    implicitHeight: col.implicitHeight
    function tone(base, v) { const l = Claude.level(v); return l === 2 ? Config.colors.error : l === 1 ? "#f2b84b" : base }

    Column {
        id: col
        width: parent.width
        spacing: 8
        Header { width: parent.width; title: "Claude"; subtitle: Claude.hasData ? "Usage limits" : "No usage data yet, start a Claude Code session" }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 28
            opacity: Claude.hasData ? 1 : 0.5
            Repeater {
                model: [
                    { name: "5 hours", v: Claude.fiveHour, resets: Claude.fiveHourResets, base: Config.colors.primary },
                    { name: "Week", v: Claude.week, resets: Claude.weekResets, base: Config.colors.tertiary }
                ]
                delegate: Column {
                    required property var modelData
                    spacing: 6
                    Item {
                        width: 84; height: 84
                        Ring { anchors.fill: parent; value: modelData.v; tone: root.tone(modelData.base, modelData.v); stroke: 7 }
                        Label { anchors.centerIn: parent; text: Math.round(modelData.v * 100) + "%"; size: 18; font.weight: Font.Bold }
                    }
                    Label { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.name; size: 12 }
                    Label { anchors.horizontalCenter: parent.horizontalCenter; visible: !!modelData.resets
                        text: "resets in " + Claude.countdown(modelData.resets); size: 11; font.weight: Font.Normal; color: Config.colors.on_surface_variant }
                }
            }
        }
    }
}
