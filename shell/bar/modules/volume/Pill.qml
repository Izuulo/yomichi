// Volume: icon + %, "muted"; scroll ±5 %, right or middle click = mute.
import QtQuick
import qs.services
import qs.core

Pill {
    fg: Audio.muted ? Config.colors.on_surface_variant : Config.colors.tertiary
    onWheel: dir => Audio.step(-dir * 0.05)
    onRightClicked: Audio.toggleMute(Audio.sink)
    onMiddleClicked: Audio.toggleMute(Audio.sink)
    Label {
        text: Audio.icon(Audio.sink, Audio.volume, Audio.muted) + "\u2002\u2009" + (Audio.muted ? "muted" : Math.round(Audio.volume * 100) + "%")
        color: parent.parent.fg
    }
}
