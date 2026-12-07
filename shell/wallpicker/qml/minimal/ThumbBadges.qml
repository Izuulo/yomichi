import QtQuick

// The little marks every picker card carries, laid over the card (anchors.fill it):
// type pill (WE / VID) bottom-left, favourite heart top-right, applied tick bottom-right.
// `inset` moves them in from the card edges (e.g. for skewed shapes).
Item {
  id: tb

  property var colors
  property string kind: ""          // "WE" | "VID" | ""
  property bool favourite: false
  property bool applied: false
  property real inset: 8
  property real leftInset: inset
  property real rightInset: inset

  Rectangle {
    visible: tb.kind !== ""
    anchors.left: parent.left; anchors.bottom: parent.bottom
    anchors.leftMargin: tb.leftInset; anchors.bottomMargin: tb.inset
    width: kindText.implicitWidth + 12; height: 18; radius: 9
    color: tb.colors ? tb.colors.alpha(tb.colors.surface, 0.75) : "#c0131315"
    Text {
      id: kindText
      anchors.centerIn: parent
      text: tb.kind
      font.family: tb.colors ? tb.colors.font : "monospace"
      font.pixelSize: 9
      font.weight: Font.Bold
      color: tb.colors ? tb.colors.primary : "#9499b2"
    }
  }

  Text {
    visible: tb.favourite
    anchors.right: parent.right; anchors.top: parent.top
    anchors.rightMargin: tb.rightInset; anchors.topMargin: tb.inset
    text: "\u{f02d1}"
    font.family: tb.colors ? tb.colors.iconFont : "Symbols Nerd Font"
    font.pixelSize: 14
    color: tb.colors ? tb.colors.primary : "#9499b2"
    style: Text.Raised
    styleColor: "#80000000"
  }

  Rectangle {
    visible: tb.applied
    anchors.right: parent.right; anchors.bottom: parent.bottom
    anchors.rightMargin: tb.rightInset; anchors.bottomMargin: tb.inset
    width: 18; height: 18; radius: 9
    color: tb.colors ? tb.colors.tertiary : "#ab9872"
    Text {
      anchors.centerIn: parent
      text: "\u{f012c}"
      font.family: tb.colors ? tb.colors.iconFont : "Symbols Nerd Font"
      font.pixelSize: 11
      color: tb.colors ? tb.colors.surface : "#131315"
    }
  }
}
