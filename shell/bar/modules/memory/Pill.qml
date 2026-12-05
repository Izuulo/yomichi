import QtQuick
import qs.services
import qs.core

Pill {
    fg: Config.colors.secondary
    Label { text: String.fromCodePoint(0xF538) + " " + Math.round(Sys.memPct) + "%"; color: parent.parent.fg }
}
