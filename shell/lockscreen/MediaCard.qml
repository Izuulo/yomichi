// Now playing: cover art, title/artist, progress and prev / play-pause / next.
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import Quickshell.Services.Mpris

Rectangle {
    id: card
    required property var lockRoot
    readonly property var c: lockRoot.colors

    // prefer whatever is playing, else the first player that has a title
    readonly property var player: {
        const ps = Mpris.players.values
        let best = null
        for (const p of ps) {
            if (p.isPlaying) return p
            if (!best && p.trackTitle) best = p
        }
        return best
    }

    visible: opacity > 0
    opacity: player ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 300 } }

    implicitWidth: 440
    implicitHeight: 116
    radius: 18
    color: Qt.alpha(c.surface_container, 0.62)
    border.width: 1
    border.color: Qt.alpha(c.primary, 0.28)

    // MPRIS position isn't pushed, poll it while playing
    Timer {
        interval: 1000; repeat: true
        running: card.player?.isPlaying ?? false
        onTriggered: card.player.positionChanged()
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 14

        ClippingRectangle {
            Layout.preferredWidth: 88
            Layout.preferredHeight: 88
            radius: 12
            color: card.c.surface_container_high
            Image {
                anchors.fill: parent
                source: card.player?.trackArtUrl ?? ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize: Qt.size(176, 176)
            }
            Text {
                anchors.centerIn: parent
                visible: !(card.player?.trackArtUrl)
                text: "󰎆"
                color: card.c.primary
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 34
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Text {
                Layout.fillWidth: true
                text: card.player?.trackTitle || "nothing playing"
                color: card.c.on_surface
                elide: Text.ElideRight
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 16
                font.weight: Font.Bold
            }
            Text {
                Layout.fillWidth: true
                text: card.player?.trackArtist ?? ""
                color: card.c.on_surface_variant
                elide: Text.ElideRight
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 13
            }
            // progress
            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: 8
                implicitHeight: 4
                radius: 2
                color: Qt.alpha(card.c.on_surface, 0.15)
                visible: (card.player?.lengthSupported ?? false) && card.player.length > 0
                Rectangle {
                    height: parent.height
                    radius: 2
                    color: card.c.primary
                    width: card.player && card.player.length > 0
                        ? parent.width * Math.min(1, card.player.position / card.player.length) : 0
                    Behavior on width { NumberAnimation { duration: 900 } }
                }
            }
            RowLayout {
                Layout.topMargin: 4
                spacing: 18
                Repeater {
                    model: [
                        { icon: "󰒮", act: "prev" },
                        { icon: card.player?.isPlaying ? "󰏤" : "󰐊", act: "toggle" },
                        { icon: "󰒭", act: "next" }
                    ]
                    Text {
                        required property var modelData
                        text: modelData.icon
                        color: hover.hovered ? card.c.primary : card.c.on_surface
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: modelData.act === "toggle" ? 24 : 19
                        Behavior on color { ColorAnimation { duration: 120 } }
                        scale: tap.pressed ? 0.85 : 1
                        Behavior on scale { NumberAnimation { duration: 90 } }
                        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            id: tap
                            onTapped: {
                                const p = card.player
                                if (!p) return
                                if (parent.modelData.act === "prev") p.previous()
                                else if (parent.modelData.act === "next") p.next()
                                else p.togglePlaying()
                            }
                        }
                    }
                }
            }
        }
    }
}
