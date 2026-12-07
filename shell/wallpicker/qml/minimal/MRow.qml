import QtQuick

// Settings row: label (+ optional description) on the left, the control on the right.
// wide = control goes under the label, full width (long chip lists, text fields).
Item {
  id: r

  property var colors
  property string label: ""
  property string description: ""
  property bool wide: false
  default property alias control: slot.data

  width: parent ? parent.width : implicitWidth
  implicitHeight: wide ? texts.height + 8 + slot.childrenRect.height + 6
                       : Math.max(texts.height, slot.childrenRect.height) + 12
  opacity: enabled ? 1 : 0.45

  Column {
    id: texts
    anchors.left: parent.left
    anchors.right: r.wide ? parent.right : slot.left
    anchors.rightMargin: r.wide ? 0 : 16
    anchors.top: parent.top
    anchors.topMargin: r.wide ? 4 : Math.max(6, (r.implicitHeight - height) / 2)
    spacing: 2
    Text {
      width: parent.width
      text: r.label
      wrapMode: Text.WordWrap
      font.family: r.colors ? r.colors.font : "sans"
      font.pixelSize: 13
      color: r.colors ? r.colors.surfaceText : "#ddd"
    }
    Text {
      visible: r.description !== ""
      width: parent.width
      text: r.description
      wrapMode: Text.WordWrap
      font.family: r.colors ? r.colors.font : "sans"
      font.pixelSize: 11
      lineHeight: 1.15
      color: r.colors ? r.colors.alpha(r.colors.surfaceText, 0.5) : "#888"
    }
  }
  Item {
    id: slot
    anchors.right: parent.right
    anchors.left: r.wide ? parent.left : undefined
    anchors.top: r.wide ? texts.bottom : parent.top
    anchors.topMargin: r.wide ? 8 : Math.max(6, (r.implicitHeight - height) / 2)
    width: r.wide ? r.width : childrenRect.width
    height: childrenRect.height
  }
}
