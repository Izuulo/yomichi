import QtQuick
import qs.services
import qs.core

Pill {
    fg: Config.colors.primary
    Label { text: String.fromCodePoint(0xF4BC) + "\u2002\u2009" + Math.round(Sys.cpu) + "%"; color: parent.parent.fg }
}
