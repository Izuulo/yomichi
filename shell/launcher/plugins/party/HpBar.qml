// A member's HP as a bar (green above half, yellow above a fifth, red below) and its status as a chip: BRN, PSN, TOX,
// PAR, SLP, FRZ, or FNT while fainted (until healed back to half). `share` is the stored 0–1 share (missing = full).
// Used by MemberCard, the Box details, the summary, the pre-match screen and Match.qml (bigger there).
import QtQuick

Row {
    id: hb
    property real share: 1
    property string status: ""
    property bool fainted: false
    property real barWidth: 70
    property real barHeight: 4
    property string font: ""
    property bool chip: true                     // false: the bar alone (the team strip)
    spacing: 5

    readonly property var names: ({ brn: "BRN", psn: "PSN", tox: "TOX", par: "PAR", slp: "SLP", frz: "FRZ" })
    readonly property var tints: ({ brn: "#EE8130", psn: "#A33EA1", tox: "#A33EA1", par: "#F7D02C", slp: "#8d9199",
                                    frz: "#96D9D6", fnt: "#e5534b" })
    readonly property string label: fainted ? "FNT" : names[status] || ""
    readonly property color tint: tints[fainted ? "fnt" : status] || "#8d9199"
    readonly property real clamped: Math.max(0, Math.min(1, share))

    // A member's stored share (missing hp = full).
    function shareOf(m) { return m && typeof m.hp === "number" ? m.hp : 1 }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: hb.barWidth; height: hb.barHeight; radius: hb.barHeight / 2
        color: Qt.alpha("#8d9199", 0.35)
        Rectangle {
            width: parent.width * hb.clamped; height: parent.height; radius: parent.radius
            color: hb.clamped > 0.5 ? "#4caf50" : hb.clamped > 0.2 ? "#f2c037" : "#e5534b"
            Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutQuad } }
        }
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        visible: hb.chip && hb.label !== ""
        width: chipText.implicitWidth + 8; height: chipText.implicitHeight + 2; radius: 4
        color: hb.tint
        Text {
            id: chipText
            anchors.centerIn: parent
            text: hb.label
            font.family: hb.font
            font.pixelSize: Math.max(8, hb.barHeight * 2 + 1)
            font.weight: Font.Bold
            color: "#1a1a1a"
        }
    }
}
