import QtQuick

// One icon in the rail. `active` = its panel/sheet is open, `on` = toggle state (random running).
Item {
  id: btn

  property var colors
  property string icon: ""
  property string label: ""
  property bool active: false
  property bool on: false
  signal clicked()

  width: 44
  height: 44

  Rectangle {
    anchors.fill: parent
    radius: 12
    color: !btn.colors ? "transparent"
      : btn.active ? btn.colors.alpha(btn.colors.primary, 0.22)
      : hover.hovered ? btn.colors.alpha(btn.colors.surfaceText, 0.08)
      : "transparent"
    Behavior on color { ColorAnimation { duration: 140 } }
  }

  // small indicator dot for toggles that are running
  Rectangle {
    visible: btn.on
    width: 6; height: 6; radius: 3
    anchors.right: parent.right; anchors.top: parent.top
    anchors.margins: 6
    color: btn.colors ? btn.colors.primary : "#9499b2"
  }

  Text {
    anchors.centerIn: parent
    text: btn.icon
    font.family: btn.colors ? btn.colors.iconFont : "Symbols Nerd Font"
    font.pixelSize: 20
    color: !btn.colors ? "#c2bfc1"
      : (btn.active || btn.on) ? btn.colors.primary
      : btn.colors.alpha(btn.colors.surfaceText, hover.hovered ? 1 : 0.72)
    Behavior on color { ColorAnimation { duration: 140 } }
  }

  HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
  TapHandler { onTapped: btn.clicked() }

  // tooltip to the right of the rail
  Rectangle {
    id: tip
    visible: opacity > 0
    opacity: hover.hovered && !btn.active ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 120 } }
    x: btn.width + 14
    anchors.verticalCenter: parent.verticalCenter
    width: tipText.implicitWidth + 18
    height: 26
    radius: 8
    color: btn.colors ? btn.colors.alpha(btn.colors.surfaceContainerHigh, 0.95) : "#2a2a2b"
    border.width: 1
    border.color: btn.colors ? btn.colors.alpha(btn.colors.outline, 0.3) : "#444"
    Text {
      id: tipText
      anchors.centerIn: parent
      text: btn.label
      font.family: btn.colors ? btn.colors.font : "monospace"
      font.pixelSize: 12
      color: btn.colors ? btn.colors.surfaceText : "#ddd"
    }
  }
}
