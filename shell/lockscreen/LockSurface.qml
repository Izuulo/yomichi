// What one screen shows. The main screen (lockRoot.mainScreen) gets the full UI; others only the dimmed, blurred wallpaper
// (typing still works whichever screen has keyboard focus).
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

FocusScope {
    id: surf
    required property var lockRoot
    property bool isMain: true
    readonly property var c: lockRoot.colors

    focus: true
    Keys.onPressed: event => lockRoot.handleKey(event)

    // 0 -> 1 when the lock appears, back towards 0 when unlocking
    property real reveal: 0
    Component.onCompleted: { forceActiveFocus(); revealIn.start() }
    NumberAnimation { id: revealIn; target: surf; property: "reveal"; from: 0; to: 1; duration: 650; easing.type: Easing.OutCubic }
    NumberAnimation { id: revealOut; target: surf; property: "reveal"; to: 0; duration: 400; easing.type: Easing.InCubic }
    Connections {
        target: surf.lockRoot
        function onUnlockingChanged() { if (surf.lockRoot.unlocking) revealOut.start() }
    }

    SystemClock { id: clock; precision: SystemClock.Seconds }

    // ---------------- background: blurred wallpaper that zooms out + sharpens in reverse ----------------
    Image {
        id: wall
        anchors.fill: parent
        source: surf.lockRoot.wallpaper
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(surf.width, surf.height)
        asynchronous: false
        cache: false
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: wall
        blurEnabled: true
        blurMax: 48
        blur: 0.15 + 0.45 * surf.reveal
        brightness: (surf.isMain ? -0.12 : -0.3) * surf.reveal
        saturation: 0.1
        scale: 1.0 + 0.08 * surf.reveal
    }
    // soft vignette so text stays readable on bright wallpapers
    Rectangle {
        anchors.fill: parent
        opacity: surf.reveal
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha(surf.c.surface, 0.35) }
            GradientStop { position: 0.45; color: Qt.alpha(surf.c.surface, 0.05) }
            GradientStop { position: 1.0; color: Qt.alpha(surf.c.surface, 0.55) }
        }
    }

    // ---------------- foreground ----------------
    Item {
        id: fg
        anchors.fill: parent
        visible: surf.isMain          // only the main screen shows the clock/password; others are just wallpaper
        opacity: surf.reveal
        transform: Translate { y: 40 * (1 - surf.reveal) }

        ColumnLayout {
            id: centre
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: surf.isMain ? -60 : -parent.height * 0.12
            spacing: 0

            Text {
                Layout.alignment: Qt.AlignHCenter
                visible: surf.isMain
                text: {
                    const h = clock.hours
                    return h < 5 ? "still up?" : h < 12 ? "good morning" : h < 18 ? "good afternoon" : "good evening"
                }
                color: surf.c.on_surface_variant
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 20
                font.letterSpacing: 2
            }

            // HH:MM with rolling digits and a breathing colon
            Row {
                id: clockRow
                Layout.alignment: Qt.AlignHCenter
                spacing: 0
                readonly property string hh: String(clock.hours).padStart(2, "0")
                readonly property string mm: String(clock.minutes).padStart(2, "0")
                Repeater {
                    model: 5
                    Item {
                        required property int index
                        width: index === 2 ? colon.implicitWidth : digit.implicitWidth
                        height: digit.implicitHeight
                        Digit {
                            id: digit
                            visible: parent.index !== 2
                            value: [clockRow.hh[0], clockRow.hh[1], "", clockRow.mm[0], clockRow.mm[1]][parent.index]
                            color: surf.c.on_surface
                            font.family: "JetBrainsMono Nerd Font"
                            font.weight: Font.ExtraBold
                            font.pixelSize: surf.isMain ? 150 : 120
                        }
                        Text {
                            id: colon
                            visible: parent.index === 2
                            text: ":"
                            color: surf.c.primary
                            font: digit.font
                            opacity: clock.seconds % 2 === 0 ? 1 : 0.35
                            Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.InOutSine } }
                        }
                    }
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: -6
                text: Qt.formatDate(clock.date, "dddd, d MMMM").toLowerCase()
                color: surf.c.on_surface
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 20
            }

            // ---- password pill ----
            Rectangle {
                id: pill
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: surf.isMain ? 56 : 40
                implicitWidth: surf.isMain ? Math.max(340, dots.implicitWidth + 64) : 240
                implicitHeight: surf.isMain ? 56 : 40
                Behavior on implicitWidth { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                radius: height / 2
                color: Qt.alpha(surf.c.surface_container, 0.7)
                border.width: 2
                border.color: surf.lockRoot.message !== "" ? surf.c.error
                    : surf.lockRoot.buffer.length > 0 ? surf.c.primary
                    : Qt.alpha(surf.c.primary, 0.35)
                Behavior on border.color { ColorAnimation { duration: 200 } }
                transform: Translate { id: shakeX }

                Text {
                    anchors.centerIn: parent
                    visible: surf.lockRoot.buffer.length === 0
                    text: surf.lockRoot.message !== "" ? surf.lockRoot.message
                        : surf.isMain ? (surf.lockRoot.hintText ?? "type to unlock") : "locked"
                    color: surf.lockRoot.message !== "" ? surf.c.error : surf.c.on_surface_variant
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: surf.isMain ? 15 : 13
                    opacity: 0.85
                }

                Row {
                    id: dots
                    anchors.centerIn: parent
                    spacing: surf.isMain ? 10 : 7
                    Repeater {
                        model: Math.min(surf.lockRoot.buffer.length, 24)
                        Rectangle {
                            id: dot
                            required property int index
                            width: surf.isMain ? 12 : 8
                            height: width
                            radius: width / 2
                            color: surf.c.primary
                            scale: 0
                            Component.onCompleted: popIn.start()
                            NumberAnimation { id: popIn; target: dot; property: "scale"; from: 0; to: 1; duration: 220; easing.type: Easing.OutBack; easing.overshoot: 3 }
                            // wave while PAM is checking
                            SequentialAnimation on opacity {
                                running: surf.lockRoot.authenticating
                                loops: Animation.Infinite
                                onRunningChanged: if (!running) dot.opacity = 1
                                PauseAnimation { duration: dot.index * 60 }
                                NumberAnimation { to: 0.25; duration: 300 }
                                NumberAnimation { to: 1; duration: 300 }
                            }
                        }
                    }
                }

                SequentialAnimation {
                    id: shake
                    NumberAnimation { target: shakeX; property: "x"; to: -18; duration: 50 }
                    NumberAnimation { target: shakeX; property: "x"; to: 15; duration: 70 }
                    NumberAnimation { target: shakeX; property: "x"; to: -10; duration: 70 }
                    NumberAnimation { target: shakeX; property: "x"; to: 6; duration: 70 }
                    NumberAnimation { target: shakeX; property: "x"; to: 0; duration: 90; easing.type: Easing.OutCubic }
                }
                Connections {
                    target: surf.lockRoot
                    function onFailed() { shake.restart() }
                }
            }

            Cat {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 26
                visible: surf.isMain
                lockRoot: surf.lockRoot
            }
        }

        MediaCard {
            visible: surf.isMain && opacity > 0
            lockRoot: surf.lockRoot
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 56
        }

        // ---- power buttons (bottom-right). Click once to arm, again within 3 s to run ----
        Row {
            visible: surf.isMain
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 40
            spacing: 14
            property string armed: ""
            Timer { id: disarm; interval: 3000; onTriggered: parent.armed = "" }
            Repeater {
                model: [
                    { id: "suspend", icon: "󰤄", label: "sleep",     cmd: ["systemctl", "suspend"] },
                    { id: "reboot",  icon: "󰜉", label: "restart",   cmd: ["systemctl", "reboot"] },
                    { id: "off",     icon: "󰐥", label: "shut down", cmd: ["systemctl", "poweroff"] }
                ]
                Rectangle {
                    id: btn
                    required property var modelData
                    readonly property bool isArmed: parent.armed === modelData.id
                    width: isArmed ? label.implicitWidth + 64 : 48
                    height: 48
                    radius: 24
                    Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    color: isArmed ? surf.c.error : hov.hovered ? Qt.alpha(surf.c.primary, 0.25) : Qt.alpha(surf.c.surface_container, 0.6)
                    Behavior on color { ColorAnimation { duration: 150 } }
                    clip: true
                    Row {
                        anchors.centerIn: parent
                        spacing: 8
                        Text {
                            text: btn.modelData.icon
                            color: btn.isArmed ? surf.c.surface : surf.c.on_surface
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 20
                        }
                        Text {
                            id: label
                            visible: btn.isArmed
                            text: btn.modelData.label + "?"
                            color: surf.c.surface
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 14
                            font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: {
                            const row = btn.parent
                            if (btn.isArmed) { row.armed = ""; if (!surf.lockRoot.preview) { runner.command = btn.modelData.cmd; runner.running = true } }
                            else { row.armed = btn.modelData.id; disarm.restart() }
                        }
                    }
                }
            }
        }
    }

    Process { id: runner }
}
