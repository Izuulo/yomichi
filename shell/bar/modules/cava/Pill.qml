// Spectrum while Spotify plays (cava, 32 bars, 60 fps), drawn as two stacked rows of bars like waybar's. Click = play/pause.
import QtQuick
import Quickshell.Services.Mpris
import qs.services
import qs.core

Pill {
    id: p
    panel: false
    padL: 10; padR: 10
    shown: Cava.active && Cava.bars.length > 0
    Component.onCompleted: Cava.wanted = true
    Component.onDestruction: Cava.wanted = false
    onClicked: { const s = Mpris.players.values.find(x => x.identity === "Spotify"); if (s) s.togglePlaying() }
    Item {
        width: 32 * 4 - 1
        height: 18
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: 32
            Rectangle {
                required property int index
                readonly property real v: (Cava.bars[index] || 0) / 16
                x: index * 4
                width: 3
                height: Math.max(1, v * 18)
                y: 18 - height
                radius: 1
                color: Config.colors.primary
            }
        }
    }
}
