// Bar / dropdown text in the bar's font (JetBrainsMono Nerd Font, semibold).
import QtQuick
import qs.services

Text {
    property real size: 13
    color: Config.colors.on_surface
    font.family: Config.font
    font.pixelSize: size
    font.weight: Font.DemiBold
    verticalAlignment: Text.AlignVCenter
    textFormat: Text.PlainText
    elide: Text.ElideRight
}
