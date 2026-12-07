import QtQuick

Text {
  property var colors
  font.family: colors ? colors.font : "monospace"
  font.pixelSize: 10
  font.letterSpacing: 1.2
  font.capitalization: Font.AllUppercase
  color: colors ? colors.alpha(colors.surfaceText, 0.55) : "#999"
}
