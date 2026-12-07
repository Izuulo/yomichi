import QtQuick

// Small switch.
Item {
  id: t

  property var colors
  property bool checked: false
  signal toggled(bool value)

  implicitWidth: 40
  implicitHeight: 24
  opacity: enabled ? 1 : 0.4

  Rectangle {
    anchors.fill: parent
    radius: height / 2
    color: !t.colors ? "#444" : t.checked ? t.colors.primary : t.colors.alpha(t.colors.surfaceText, 0.14)
    Behavior on color { ColorAnimation { duration: 140 } }
  }
  Rectangle {
    width: 18; height: 18; radius: 9
    anchors.verticalCenter: parent.verticalCenter
    x: t.checked ? t.width - width - 3 : 3
    color: !t.colors ? "#ddd" : t.checked ? t.colors.primaryText : t.colors.surfaceText
    Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
  }
  HoverHandler { enabled: t.enabled; cursorShape: Qt.PointingHandCursor }
  TapHandler { enabled: t.enabled; onTapped: t.toggled(!t.checked) }
}
