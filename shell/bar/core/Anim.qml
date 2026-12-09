// A NumberAnimation on one of the shared motion tokens (services/Motion.qml), e.g.
//   Behavior on x { Anim { kind: "spatial" } }    Anim { target: t; property: "opacity"; to: 1; kind: "effectsFast" }
// `duration` can still be overridden (e.g. a shorter exit).
import QtQuick
import qs.services

NumberAnimation {
    property string kind: "spatial"
    readonly property var token: Motion.token(kind)
    duration: token.duration
    easing.type: Easing.BezierSpline
    easing.bezierCurve: token.curve
}
