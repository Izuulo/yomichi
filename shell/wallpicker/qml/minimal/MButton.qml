import QtQuick

// Pill button. primary = filled with the accent colour, danger = error colour.
Rectangle {
  id: b

  property var colors
  property string text: ""
  property string icon: ""
  property bool primary: false
  property bool danger: false
  signal clicked()

  readonly property color _accent: !colors ? "#f2f2f2" : danger ? colors.error : colors.primary
  implicitWidth: row.implicitWidth + 28
  implicitHeight: 34
  radius: height / 2
  opacity: enabled ? 1 : 0.4
  color: !colors ? "#333"
    : primary ? (hover.hovered ? Qt.lighter(_accent, 1.08) : _accent)
    : danger ? colors.alpha(colors.error, hover.hovered ? 0.24 : 0.14)
    : colors.alpha(colors.surfaceText, hover.hovered ? 0.12 : 0.06)
  Behavior on color { ColorAnimation { duration: 120 } }

  Row {
    id: row
    anchors.centerIn: parent
    spacing: 7
    Text {
      visible: b.icon !== ""
      anchors.verticalCenter: parent.verticalCenter
      text: b.icon
      font.family: b.colors ? b.colors.iconFont : "Symbols Nerd Font"
      font.pixelSize: 15
      color: b._fg
    }
    Text {
      visible: b.text !== ""
      anchors.verticalCenter: parent.verticalCenter
      text: b.text
      font.family: b.colors ? b.colors.font : "sans"
      font.pixelSize: 13
      font.weight: b.primary ? Font.DemiBold : Font.Medium
      color: b._fg
    }
  }
  readonly property color _fg: !colors ? "#ddd"
    : primary ? (danger ? colors.errorText : colors.primaryText)
    : danger ? colors.error : colors.surfaceText

  HoverHandler { id: hover; enabled: b.enabled; cursorShape: Qt.PointingHandCursor }
  // ReleaseWithinBounds grabs the press, so a parent card's TapHandler never sees the click
  TapHandler { enabled: b.enabled; gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: b.clicked() }
}
