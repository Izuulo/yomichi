import QtQuick
import qs.services
import qs.core

Pill {
    fg: Config.colors.secondary
    Label { text: String.fromCodePoint(0xF538) + "\u2002\u2009" + Math.round(Sys.memPct) + "%"; color: parent.parent.fg }
}
