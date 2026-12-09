// A ColorAnimation on a shared motion token (services/Motion.qml); colours default to `effectsFast`.
import QtQuick
import qs.services

ColorAnimation {
    property string kind: "effectsFast"
    readonly property var token: Motion.token(kind)
    duration: token.duration
    easing.type: Easing.BezierSpline
    easing.bezierCurve: token.curve
}
