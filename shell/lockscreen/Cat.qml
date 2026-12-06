// The guard cat. Sleeps (with drifting z's) until you type, watches while you type,
// thinks while PAM checks, gets grumpy on a wrong password, cheers when you get in.
import QtQuick

Item {
    id: cat
    required property var lockRoot
    property real now: Date.now()
    property bool grumpy: false

    readonly property string mood: lockRoot.unlocking ? "happy"
        : grumpy ? "grumpy"
        : lockRoot.authenticating ? "thinking"
        : (now - lockRoot.lastKey < 8000 || lockRoot.buffer.length > 0) ? "awake"
        : "asleep"

    readonly property var faces: ({
        asleep:   "( =^-ω-^= )",
        awake:    "( =^･ω･^= )",
        thinking: "( =^･ω･^= ) …",
        grumpy:   "( =`ω´= ) !!",
        happy:    "( =^▽^= ) ♪"
    })

    implicitWidth: face.implicitWidth
    implicitHeight: face.implicitHeight

    Timer { interval: 1000; running: true; repeat: true; onTriggered: cat.now = Date.now() }
    Timer { id: grumpyTimer; interval: 2200; onTriggered: cat.grumpy = false }

    Connections {
        target: cat.lockRoot
        function onKeyTyped() { cat.now = Date.now(); hop.restart() }
        function onFailed() { cat.grumpy = true; grumpyTimer.restart() }
    }

    Text {
        id: face
        anchors.horizontalCenter: parent.horizontalCenter
        text: cat.faces[cat.mood]
        color: cat.mood === "grumpy" ? cat.lockRoot.colors.error : cat.lockRoot.colors.primary
        font.family: "Noto Sans CJK JP"
        font.pixelSize: 28
        transformOrigin: Item.Bottom
        Behavior on color { ColorAnimation { duration: 250 } }

        // slow breathing while asleep
        SequentialAnimation on scale {
            running: cat.mood === "asleep"
            loops: Animation.Infinite
            onRunningChanged: if (!running) face.scale = 1
            NumberAnimation { to: 1.04; duration: 1800; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1.0;  duration: 1800; easing.type: Easing.InOutSine }
        }
    }

    // little hop on every key
    SequentialAnimation {
        id: hop
        NumberAnimation { target: face; property: "y"; to: -7; duration: 70; easing.type: Easing.OutQuad }
        NumberAnimation { target: face; property: "y"; to: 0; duration: 260; easing.type: Easing.OutBounce }
    }

    // happy jump when unlocking
    SequentialAnimation {
        running: cat.mood === "happy"
        NumberAnimation { target: face; property: "y"; to: -22; duration: 160; easing.type: Easing.OutQuad }
        NumberAnimation { target: face; property: "y"; to: 0; duration: 240; easing.type: Easing.OutBounce }
    }

    // drifting z's while asleep
    Repeater {
        model: 3
        Text {
            id: z
            required property int index
            text: "z"
            color: cat.lockRoot.colors.on_surface_variant
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 14 + index * 4
            x: face.x + face.width + 4
            y: face.y
            opacity: 0
            visible: cat.mood === "asleep"
            SequentialAnimation {
                running: z.visible
                loops: Animation.Infinite
                PauseAnimation { duration: z.index * 900 }
                ParallelAnimation {
                    NumberAnimation { target: z; property: "y"; from: face.y + 6; to: face.y - 46; duration: 2700; easing.type: Easing.OutSine }
                    NumberAnimation { target: z; property: "x"; from: face.x + face.width; to: face.x + face.width + 26; duration: 2700; easing.type: Easing.InOutSine }
                    SequentialAnimation {
                        NumberAnimation { target: z; property: "opacity"; from: 0; to: 0.9; duration: 700 }
                        NumberAnimation { target: z; property: "opacity"; to: 0; duration: 2000 }
                    }
                }
                PauseAnimation { duration: (2 - z.index) * 900 }
            }
        }
    }
}
