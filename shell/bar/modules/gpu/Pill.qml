import QtQuick
import qs.services
import qs.core

Pill {
    fg: Config.colors.tertiary
    Label { text: String.fromCodePoint(0xF08AE) + "\u2002\u2009" + (Sys.gpu.temp >= 0 ? Math.round(Sys.gpu.temp) + "°" : "–"); color: parent.parent.fg }
}
