// A round gauge: an arc filled to `value` (0..1) with a big number in the middle and a caption below.
import QtQuick
import QtQuick.Shapes
import qs.services

Item {
    id: g
    property real value: 0
    property string text: Math.round(value * 100) + "%"
    property string caption: ""
    property int glyph: 0
    property color tone: Config.colors.primary
    implicitWidth: 96
    implicitHeight: 96 + (caption ? 20 : 0)
    readonly property real d: Math.min(width, implicitHeight - (caption ? 20 : 0))
    readonly property var c: Config.colors

    Shape {
        width: g.d; height: g.d
        anchors.horizontalCenter: parent.horizontalCenter
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Qt.alpha(g.c.on_surface, 0.10); strokeWidth: 7; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: g.d / 2; centerY: g.d / 2; radiusX: g.d / 2 - 5; radiusY: g.d / 2 - 5; startAngle: 135; sweepAngle: 270 }
        }
        ShapePath {
            strokeColor: g.tone; strokeWidth: 7; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: g.d / 2; centerY: g.d / 2; radiusX: g.d / 2 - 5; radiusY: g.d / 2 - 5; startAngle: 135; sweepAngle: 270 * Math.max(0.001, Math.min(1, g.value))
                Behavior on sweepAngle { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } } }
        }
        Column {
            anchors.centerIn: parent
            Label { anchors.horizontalCenter: parent.horizontalCenter; visible: !!g.glyph; text: String.fromCodePoint(g.glyph); size: 14; color: g.c.on_surface_variant }
            Label { anchors.horizontalCenter: parent.horizontalCenter; text: g.text; size: g.d * 0.2; font.weight: Font.Bold }
        }
    }
    Label {
        visible: !!g.caption
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
        text: g.caption; size: 11; font.weight: Font.Normal; color: g.c.on_surface_variant
    }
}
