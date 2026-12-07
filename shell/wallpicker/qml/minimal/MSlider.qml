import QtQuick

// Thin slider with the value on the right. `moved` fires while dragging,
// `committed` once on release (or per wheel step) - save on committed.
Item {
  id: s

  property var colors
  property real value: 0
  property real from: 0
  property real to: 100
  property real stepSize: 1
  property int decimals: 0
  property string suffix: ""
  property real valueWidth: 52
  signal moved(real value)
  signal committed(real value)

  property real _live: value
  property bool _dragging: false
  onValueChanged: if (!_dragging) _live = value

  implicitWidth: 220
  implicitHeight: 28
  opacity: enabled ? 1 : 0.4

  function _snap(v) {
    var n = Math.round((v - from) / stepSize) * stepSize + from
    n = Math.max(Math.min(from, to), Math.min(Math.max(from, to), n))
    return Number(n.toFixed(Math.max(decimals, 0)))
  }
  readonly property real _ratio: to === from ? 0 : Math.max(0, Math.min(1, (_live - from) / (to - from)))

  Item {
    id: track
    anchors.left: parent.left
    anchors.right: label.left
    anchors.rightMargin: 12
    anchors.verticalCenter: parent.verticalCenter
    height: 20

    Rectangle {
      anchors.verticalCenter: parent.verticalCenter
      width: parent.width; height: 4; radius: 2
      color: s.colors ? s.colors.alpha(s.colors.surfaceText, 0.12) : "#444"
      Rectangle {
        width: parent.width * s._ratio; height: parent.height; radius: 2
        color: s.colors ? s.colors.primary : "#9499b2"
      }
    }
    Rectangle {
      width: 14; height: 14; radius: 7
      anchors.verticalCenter: parent.verticalCenter
      x: s._ratio * (track.width - width)
      color: s.colors ? s.colors.primary : "#9499b2"
      border.width: 3
      border.color: s.colors ? s.colors.surfaceContainer : "#222"
      scale: s._dragging || hov.hovered ? 1.15 : 1
      Behavior on scale { NumberAnimation { duration: 120 } }
    }
    HoverHandler { id: hov; enabled: s.enabled; cursorShape: Qt.PointingHandCursor }
    MouseArea {
      anchors.fill: parent
      enabled: s.enabled
      preventStealing: true
      function _at(x) { return s._snap(s.from + Math.max(0, Math.min(1, x / track.width)) * (s.to - s.from)) }
      onPressed: function(m) { s._dragging = true; s._live = _at(m.x); s.moved(s._live) }
      onPositionChanged: function(m) { if (pressed) { s._live = _at(m.x); s.moved(s._live) } }
      onReleased: { s._dragging = false; s.committed(s._live) }
      onCanceled: { s._dragging = false; s._live = s.value }
      onWheel: function(w) {
        var dir = (w.angleDelta.y || w.angleDelta.x) > 0 ? 1 : -1
        s._live = s._snap(s._live + dir * s.stepSize)
        s.moved(s._live); s.committed(s._live)
      }
    }
  }
  Text {
    id: label
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    width: s.valueWidth
    horizontalAlignment: Text.AlignRight
    text: s._live.toFixed(s.decimals) + s.suffix
    font.family: s.colors ? s.colors.font : "sans"
    font.pixelSize: 12
    font.features: { "tnum": 1 }
    color: s.colors ? s.colors.alpha(s.colors.surfaceText, 0.75) : "#bbb"
  }
}
