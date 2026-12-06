// A stat hexagon like the games' summary: six spokes (HP on top, then clockwise Attack, Defense, Speed, Sp. Def,
// Sp. Atk), banded rings, a filled shape for `values` (0–1 each) and an optional second shape `values2` drawn on top
// (the IV/EV view). Labels and numbers sit outside each corner. Order of every array: the six corners as above.
import QtQuick

Item {
    id: hex
    property var values: []              // 6 numbers 0–1
    property var values2: []             // optional second shape
    property var labels: []              // 6 names
    property var numbers: []             // 6 strings under the names
    property var labelColors: []         // 6 colours (nature ▲/▼), falls back to textColor
    property color fill: "#aec9eb"
    property color fill2: "#d6bee4"
    property color ring: "#c3c7cf"
    property color textColor: "#e1e2e8"
    property color subColor: "#c3c7cf"
    property string font: ""
    property real grow: 1                // 0→1 when the Pokémon changes
    readonly property real radius: Math.max(10, Math.min(width, height) / 2 - 46)
    readonly property real cx: width / 2
    readonly property real cy: height / 2

    function corner(i, r) {
        const a = (-90 + 60 * i) * Math.PI / 180
        return Qt.point(cx + r * Math.cos(a), cy + r * Math.sin(a))
    }
    function restart() { growAnim.restart() }
    NumberAnimation { id: growAnim; target: hex; property: "grow"; from: 0.0; to: 1.0; duration: 260; easing.type: Easing.OutCubic }

    onValuesChanged: canvas.requestPaint()
    onValues2Changed: canvas.requestPaint()
    onGrowChanged: canvas.requestPaint()
    onFillChanged: canvas.requestPaint()
    onRingChanged: canvas.requestPaint()
    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        onPaint: {
            const g = getContext("2d")
            g.reset()
            const R = hex.radius
            function path(r, vals) {
                g.beginPath()
                for (let i = 0; i < 6; i++) {
                    const f = vals ? Math.max(0.04, Math.min(1, vals[i] || 0)) : 1
                    const p = hex.corner(i, r * f)
                    if (i === 0) g.moveTo(p.x, p.y); else g.lineTo(p.x, p.y)
                }
                g.closePath()
            }
            // banded rings, outside in
            for (let b = 3; b >= 1; b--) {
                path(R * b / 3, null)
                g.fillStyle = Qt.alpha(hex.ring, b % 2 ? 0.10 : 0.18)
                g.fill()
            }
            path(R, null)
            g.lineWidth = 1.5
            g.strokeStyle = Qt.alpha(hex.ring, 0.45)
            g.stroke()
            // spokes
            g.lineWidth = 1
            g.strokeStyle = Qt.alpha(hex.ring, 0.25)
            for (let i = 0; i < 6; i++) {
                const p = hex.corner(i, R)
                g.beginPath(); g.moveTo(hex.cx, hex.cy); g.lineTo(p.x, p.y); g.stroke()
            }
            function shape(vals, color, alpha) {
                if (!vals || vals.length !== 6) return
                path(R * hex.grow, vals)
                g.fillStyle = Qt.alpha(color, alpha)
                g.fill()
                g.lineWidth = 2
                g.strokeStyle = color
                g.stroke()
            }
            shape(hex.values, hex.fill, 0.55)
            shape(hex.values2, hex.fill2, 0.6)
        }
    }

    Repeater {
        model: 6
        Column {
            id: lab
            required property int index
            readonly property point at: hex.corner(index, hex.radius + 26)
            x: Math.round(at.x - width / 2)
            y: Math.round(at.y - height / 2)
            spacing: 0
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: hex.labels[lab.index] || ""
                font.family: hex.font
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: hex.labelColors[lab.index] || hex.textColor
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: text !== ""
                text: hex.numbers[lab.index] || ""
                font.family: hex.font
                font.pixelSize: 14
                font.weight: Font.Bold
                color: hex.textColor
            }
        }
    }
}
