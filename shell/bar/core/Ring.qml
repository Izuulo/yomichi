// A small ring: a full faint track and an arc from the top filled to `value` (0..1). Used by the Claude pill and panel.
import QtQuick
import QtQuick.Shapes
import qs.services

Item {
    id: r
    property real value: 0
    property color tone: Config.colors.primary
    property real stroke: 3
    implicitWidth: 18
    implicitHeight: 18

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Qt.alpha(r.tone, 0.2); strokeWidth: r.stroke; fillColor: "transparent"
            PathAngleArc { centerX: r.width / 2; centerY: r.height / 2; radiusX: r.width / 2 - r.stroke / 2; radiusY: r.height / 2 - r.stroke / 2; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeColor: r.tone; strokeWidth: r.stroke; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: r.width / 2; centerY: r.height / 2; radiusX: r.width / 2 - r.stroke / 2; radiusY: r.height / 2 - r.stroke / 2; startAngle: -90; sweepAngle: 359.9 * Math.max(0.001, Math.min(1, r.value))
                Behavior on sweepAngle { Anim { kind: "emphasizedDecel" } } }
        }
    }
    Behavior on tone { CAnim {} }
}
