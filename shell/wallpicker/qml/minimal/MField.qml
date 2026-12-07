import QtQuick

// Single-line text field. `committed` fires on Enter or when focus leaves with a changed value.
// secret = masked until focused (API keys).
Rectangle {
  id: f

  property var colors
  property string text: ""
  property string placeholder: ""
  property bool secret: false
  property bool mono: false
  property alias input: inp
  signal committed(string text)
  signal edited(string text)

  implicitWidth: 260
  implicitHeight: 34
  radius: 10
  opacity: enabled ? 1 : 0.4
  color: f.colors ? f.colors.alpha(f.colors.surfaceText, inp.activeFocus ? 0.09 : 0.05) : "#2a2a2a"
  border.width: 1
  border.color: !f.colors ? "#555" : inp.activeFocus ? f.colors.alpha(f.colors.primary, 0.7) : f.colors.alpha(f.colors.outline, 0.22)
  Behavior on border.color { ColorAnimation { duration: 120 } }

  onTextChanged: if (!inp.activeFocus) inp.text = text

  TextInput {
    id: inp
    anchors.fill: parent
    anchors.leftMargin: 12
    anchors.rightMargin: 12
    verticalAlignment: TextInput.AlignVCenter
    clip: true
    text: f.text
    selectByMouse: true
    echoMode: f.secret && !activeFocus ? TextInput.Password : TextInput.Normal
    font.family: f.mono ? "monospace" : (f.colors ? f.colors.font : "sans")
    font.pixelSize: f.mono ? 12 : 13
    color: f.colors ? f.colors.surfaceText : "#ddd"
    selectionColor: f.colors ? f.colors.alpha(f.colors.primary, 0.4) : "#556"
    onTextEdited: f.edited(text)
    onAccepted: { if (text !== f.text) f.committed(text); focus = false }
    onActiveFocusChanged: if (!activeFocus && text !== f.text) f.committed(text)
    // Esc undoes an edit; with nothing to undo it falls through and closes the panel/sheet
    Keys.onEscapePressed: function(e) {
      if (text !== f.text) { text = f.text; e.accepted = true }
      else { focus = false; e.accepted = false }
    }

    Text {
      anchors.fill: parent
      verticalAlignment: Text.AlignVCenter
      visible: inp.text === "" && !inp.activeFocus
      text: f.placeholder
      elide: Text.ElideRight
      font: inp.font
      color: f.colors ? f.colors.alpha(f.colors.surfaceText, 0.35) : "#777"
    }
  }
}
