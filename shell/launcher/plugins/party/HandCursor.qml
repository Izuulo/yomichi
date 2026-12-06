// The Box's pointer: a small gloved hand pointing down at a slot, as in the games, bobbing 3 px unless it holds a
// Pokémon. Our own drawing: one outline pass, then the fill, so the parts read as one shape. The finger tip is at
// (tipX, height); the parent places the hand by it.
import QtQuick

Item {
    id: hand
    property var c: ({})
    property bool holding: false
    readonly property real tipX: 11
    width: 22; height: 22

    Canvas {
        id: art
        width: 22; height: 22
        readonly property color fill: hand.c.on_surface || "#e2e2e9"
        readonly property color line: "#1a1c20"
        onFillChanged: requestPaint()

        function shapes(ctx) {
            ctx.beginPath()
            ctx.roundedRect(4, 2, 14, 10, 4, 4)          // the fist
            ctx.roundedRect(9, 8, 5, 13, 2.5, 2.5)       // the pointing finger
            ctx.roundedRect(1.5, 5, 5, 6, 2.5, 2.5)      // the thumb
            ctx.rect(6, 0.5, 10, 3)                      // the cuff
        }
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.lineJoin = "round"
            ctx.strokeStyle = line
            ctx.lineWidth = 3
            shapes(ctx); ctx.stroke()
            ctx.fillStyle = fill
            shapes(ctx); ctx.fill()
            ctx.strokeStyle = Qt.alpha(line, 0.45)       // knuckles and the cuff seam
            ctx.lineWidth = 1
            ctx.beginPath()
            ctx.moveTo(6, 4); ctx.lineTo(16, 4)
            ctx.moveTo(14.5, 6); ctx.lineTo(14.5, 11)
            ctx.moveTo(17, 7); ctx.lineTo(17, 11)
            ctx.stroke()
        }

        SequentialAnimation on y {
            running: !hand.holding && hand.visible
            loops: Animation.Infinite
            NumberAnimation { from: 0; to: -3; duration: 300; easing.type: Easing.InOutSine }
            NumberAnimation { from: -3; to: 0; duration: 300; easing.type: Easing.InOutSine }
            onStopped: art.y = 0
        }
    }
}
