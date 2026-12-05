import QtQuick
import qs.services
import qs.core

Pill {
    fg: Config.colors.primary
    Label { text: String.fromCodePoint(0xF4BC) + " " + Math.round(Sys.cpu) + "%"; color: parent.parent.fg }
}
