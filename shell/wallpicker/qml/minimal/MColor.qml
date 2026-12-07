import QtQuick

// Colour value: swatch + hex field.
Row {
  id: mc

  property var colors
  property string value: "#000000"
  signal committed(string value)

  spacing: 8
  Rectangle {
    width: 34; height: 34; radius: 10
    color: /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(mc.value) ? mc.value : "transparent"
    border.width: 1
    border.color: mc.colors ? mc.colors.alpha(mc.colors.outline, 0.4) : "#555"
  }
  MField {
    width: 110
    colors: mc.colors
    mono: true
    text: mc.value
    onCommitted: function(t) {
      var v = t.trim()
      if (v.length && v[0] !== "#") v = "#" + v
      if (/^#[0-9a-fA-F]{6}$/.test(v)) mc.committed(v.toLowerCase())
    }
  }
}
