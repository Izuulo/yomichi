pragma ComponentBehavior: Bound
import QtQuick

// One-of-many as a row of chips. model: ["a","b"] or [{ value, label }].
Flow {
  id: c

  property var colors
  property var model: []
  property var value
  signal chosen(var value)

  spacing: 6
  opacity: enabled ? 1 : 0.4

  Repeater {
    model: c.model
    Chip {
      required property var modelData
      readonly property var v: (typeof modelData === "object" && modelData !== null) ? modelData.value : modelData
      colors: c.colors
      text: (typeof modelData === "object" && modelData !== null) ? (modelData.label ?? String(modelData.value)) : String(modelData)
      icon: (typeof modelData === "object" && modelData !== null && modelData.icon) ? modelData.icon : ""
      checked: v === c.value || String(v) === String(c.value)
      onClicked: if (c.enabled) c.chosen(v)
    }
  }
}
