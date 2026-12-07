import QtQuick

// Centred modal layer used for the bigger tools (Wallhaven, Steam, Effects, full settings).
// Dims the scene; clicking the dim area closes it. Content is loaded only while open.
Item {
  id: sheet

  property var colors
  property bool open: false
  property Component content: null
  property real contentWidth: Math.min(1400, width - 160)
  property bool card: true           // false for content that draws its own chrome
  readonly property var item: loader.item
  signal closeRequested()

  visible: opacity > 0.01
  opacity: open ? 1 : 0
  Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(0, 0, 0, 0.45)
    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.AllButtons
      hoverEnabled: true          // swallow hover too, so nothing behind the sheet reacts
      // only a click well clear of the card closes it, so a near miss doesn't
      onClicked: function(m) {
        var pad = 24 + 40
        var r = loader.mapToItem(sheet, 0, 0)
        if (loader.item && m.x > r.x - pad && m.x < r.x + loader.width + pad
            && m.y > r.y - pad && m.y < r.y + loader.height + pad) return
        sheet.closeRequested()
      }
      onWheel: function(w) { w.accepted = true }
    }
  }

  Rectangle {
    visible: sheet.card && loader.item !== null
    anchors.fill: loader
    anchors.margins: -24
    scale: loader.scale
    radius: sheet.colors ? sheet.colors.radiusPanel : 18
    color: sheet.colors ? sheet.colors.alpha(sheet.colors.surfaceContainer, 0.94) : "#f0201f21"
    border.width: 1
    border.color: sheet.colors ? sheet.colors.alpha(sheet.colors.outline, 0.25) : "#40777777"
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: function(w) { w.accepted = true } }
  }

  Loader {
    id: loader
    active: sheet.open
    anchors.centerIn: parent
    sourceComponent: sheet.content
    scale: sheet.open ? 1 : 0.97
    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    focus: true
  }
  // fixed width only for the browsers; panels with their own width keep it
  Binding { target: loader; property: "width"; value: sheet.contentWidth; when: sheet.contentWidth > 0 }
}
