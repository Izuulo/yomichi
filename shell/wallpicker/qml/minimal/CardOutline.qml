import QtQuick
import QtQuick.Shapes

// Faint edge for a CardFlip face: rounded rectangle, parallelogram or hexagon (the face's mask keeps
// the inner half of the stroke).
Item {
  id: co
  property var flip
  property var colors
  readonly property color edge: colors ? colors.alpha(colors.surfaceText, 0.22) : "#38ffffff"
  Rectangle {
    visible: co.flip && co.flip.shape === "rect"
    anchors.fill: parent
    radius: co.flip ? co.flip.radius : 12
    color: "transparent"
    border.width: 1.5
    border.color: co.edge
  }
  SlantRect {
    visible: co.flip && co.flip.shape === "slant"
    flip: co.flip
    color: "transparent"
    border.width: 1.5
    border.color: co.edge
  }
  Shape {
    visible: co.flip && co.flip.shape === "hex"
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      fillColor: "transparent"
      strokeWidth: 3
      strokeColor: co.edge
      startX: co.width / 2; startY: 0
      PathLine { x: co.width;     y: co.height / 4 }
      PathLine { x: co.width;     y: co.height * 3 / 4 }
      PathLine { x: co.width / 2; y: co.height }
      PathLine { x: 0;            y: co.height * 3 / 4 }
      PathLine { x: 0;            y: co.height / 4 }
      PathLine { x: co.width / 2; y: 0 }
    }
  }
}
