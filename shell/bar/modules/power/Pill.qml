import QtQuick
import qs.services
import qs.core

Pill {
    padL: 12; padR: 14
    fg: Config.colors.error
    Label { text: "⏻"; color: parent.parent.fg }
}
