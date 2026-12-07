import QtQuick

// Integer/decimal stepper: − value +. Wheel and typing work too.
Row {
  id: n

  property var colors
  property real value: 0
  property real min: 0
  property real max: 9999
  property real step: 1
  property int decimals: 0
  property string suffix: ""
  signal committed(real value)

  spacing: 6
  opacity: enabled ? 1 : 0.4

  function _clamp(v) { return Number(Math.max(min, Math.min(max, v)).toFixed(decimals)) }
  function _bump(d) { var v = _clamp(value + d * step); if (v !== value) committed(v) }

  Chip { colors: n.colors; icon: "\u{f0374}"; onClicked: n._bump(-1) }
  MField {
    id: fld
    width: 72
    colors: n.colors
    text: Number(n.value).toFixed(n.decimals) + n.suffix
    input.horizontalAlignment: TextInput.AlignHCenter
    input.validator: DoubleValidator { bottom: n.min; top: n.max; decimals: n.decimals }
    onCommitted: function(t) {
      var v = parseFloat(t)
      if (!isNaN(v)) { v = n._clamp(v); if (v !== n.value) n.committed(v) }
      fld.input.text = Number(n.value).toFixed(n.decimals) + n.suffix
    }
    WheelHandler {
      onWheel: function(w) { n._bump((w.angleDelta.y || w.angleDelta.x) > 0 ? 1 : -1) }
    }
  }
  Chip { colors: n.colors; icon: "\u{f0415}"; onClicked: n._bump(1) }
}
