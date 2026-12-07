import QtQuick

// A CardFlip card's "/" parallelogram, filling the parent: a rounded rectangle sheared so
// its top edge starts flip.lean in from the left and its bottom edge ends flip.lean short
// of the right. Used for the face mask and the outline.
Rectangle {
  id: sr
  property var flip
  readonly property real k: flip ? flip.slant : 0
  width: parent ? parent.width - flip.lean : 0
  height: parent ? parent.height : 0
  radius: flip ? flip.radius : 0
  antialiasing: true
  transform: Matrix4x4 {
    matrix: Qt.matrix4x4(1, -sr.k, 0, sr.k * sr.height, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
  }
}
