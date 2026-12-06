import QtQuick
import qs.services
import qs.core

Pill {
    padL: 10; padR: 10
    fg: Config.colors.on_surface_variant
    Label { text: String.fromCodePoint(0xF0379); color: parent.parent.fg }
}
