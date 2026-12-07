import QtQuick

// Slide-out panel that sits to the right of the rail. Children go into the content area.
Rectangle {
  id: panel

  property var colors
  property bool open: false
  property string title: ""
  property real anchorX: 0          // x of the rail's right edge
  default property alias content: body.data
  signal closeRequested()

  width: 320
  x: open ? anchorX + 12 : anchorX - width * 0.35
  opacity: open ? 1 : 0
  visible: opacity > 0.01
  Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
  Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

  radius: colors ? colors.radiusPanel : 18
  color: colors ? colors.alpha(colors.surfaceContainer, 0.86) : "#dc201f21"
  border.width: 1
  border.color: colors ? colors.alpha(colors.outline, 0.25) : "#40777777"

  // swallow clicks so they don't reach the backdrop (which closes the picker)
  MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: function(w) { w.accepted = true } }

  Item {
    id: header
    anchors { left: parent.left; right: parent.right; top: parent.top }
    height: 52
    Text {
      anchors.left: parent.left; anchors.leftMargin: 20
      anchors.verticalCenter: parent.verticalCenter
      text: panel.title
      font.family: panel.colors ? panel.colors.font : "monospace"
      font.pixelSize: 15
      font.weight: Font.DemiBold
      color: panel.colors ? panel.colors.surfaceText : "#ddd"
    }
    Text {
      id: closeX
      anchors.right: parent.right; anchors.rightMargin: 16
      anchors.verticalCenter: parent.verticalCenter
      text: "\u{f0156}"
      font.family: panel.colors ? panel.colors.iconFont : "Symbols Nerd Font"
      font.pixelSize: 16
      color: panel.colors ? panel.colors.alpha(panel.colors.surfaceText, closeHover.hovered ? 1 : 0.5) : "#aaa"
      HoverHandler { id: closeHover; cursorShape: Qt.PointingHandCursor }
      TapHandler { onTapped: panel.closeRequested() }
    }
  }

  Item {
    id: body
    anchors { left: parent.left; right: parent.right; top: header.bottom; bottom: parent.bottom }
    anchors.margins: 16
    anchors.topMargin: 0
  }
}
