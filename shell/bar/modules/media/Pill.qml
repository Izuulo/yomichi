// Now playing: player icon (or  when paused), title · artist trimmed to 28 / 18. Hidden with no player.
import QtQuick
import qs.services
import qs.core

Pill {
    id: p
    readonly property var pl: Media.player
    shown: !!pl && !!pl.trackTitle
    fg: pl && pl.isPlaying ? Config.colors.on_surface : Config.colors.on_surface_variant
    onMiddleClicked: if (pl) pl.togglePlaying()
    onWheel: dir => { if (!pl) return; dir > 0 ? pl.next() : pl.previous() }
    Label {
        text: !p.pl ? "" : (p.pl.isPlaying ? Media.iconFor(p.pl) : String.fromCodePoint(0xF04C)) + "\u2002\u2009"
              + Media.trim(p.pl.trackTitle, 28) + (p.pl.trackArtist ? " · " + Media.trim(p.pl.trackArtist, 18) : "")
        color: p.fg
    }
}
