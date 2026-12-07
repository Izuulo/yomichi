import QtQuick

// Small rounded toggle chip used by the minimal panels.
Rectangle {
  id: chip

  property var colors
  property string text: ""
  property string icon: ""
  property bool checked: false
  signal clicked()

  implicitWidth: row.implicitWidth + 20
  implicitHeight: 30
  radius: 10
  color: !colors ? "transparent"
    : checked ? colors.alpha(colors.primary, 0.22)
    : hover.hovered ? colors.alpha(colors.surfaceText, 0.08)
    : colors.alpha(colors.surfaceText, 0.04)
  border.width: 1
  border.color: !colors ? "#555" : checked ? colors.alpha(colors.primary, 0.6) : colors.alpha(colors.outline, 0.25)
  Behavior on color { ColorAnimation { duration: 120 } }

  Row {
    id: row
    anchors.centerIn: parent
    spacing: 6
    Text {
      visible: chip.icon !== ""
      anchors.verticalCenter: parent.verticalCenter
      text: chip.icon
      font.family: chip.colors ? chip.colors.iconFont : "Symbols Nerd Font"
      font.pixelSize: 14
      color: !chip.colors ? "#ddd" : chip.checked ? chip.colors.primary : chip.colors.surfaceText
    }
    Text {
      visible: chip.text !== ""
      anchors.verticalCenter: parent.verticalCenter
      text: chip.text
      font.family: chip.colors ? chip.colors.font : "monospace"
      font.pixelSize: 12
      color: !chip.colors ? "#ddd" : chip.checked ? chip.colors.primary : chip.colors.surfaceText
    }
  }

  HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
  TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: chip.clicked() }
}
