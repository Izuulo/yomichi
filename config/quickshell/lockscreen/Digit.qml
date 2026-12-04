// One clock digit: the old value slides up and fades, the new one springs in from below.
import QtQuick

Item {
    id: d
    property string value: ""
    property color color: "white"
    property alias font: cur.font
    property string _prev: ""

    implicitWidth: cur.implicitWidth
    implicitHeight: cur.implicitHeight

    Text { id: old; font: cur.font; color: d.color; opacity: 0 }
    Text { id: cur; color: d.color; text: d.value }

    onValueChanged: {
        if (_prev !== "" && _prev !== value) {
            old.text = _prev
            anim.restart()
        }
        _prev = value
    }

    ParallelAnimation {
        id: anim
        NumberAnimation { target: old; property: "y"; from: 0; to: -d.height * 0.45; duration: 380; easing.type: Easing.InCubic }
        NumberAnimation { target: old; property: "opacity"; from: 1; to: 0; duration: 320 }
        NumberAnimation { target: cur; property: "y"; from: d.height * 0.45; to: 0; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 2 }
        NumberAnimation { target: cur; property: "opacity"; from: 0; to: 1; duration: 360 }
    }
}
