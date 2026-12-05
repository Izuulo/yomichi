// Power dropdown: session buttons and the power profile.
// Log out / Restart / Shut down need a second click ("Click again"), and nothing runs in the first 300 ms after opening.
import QtQuick
import Quickshell
import qs.services
import qs.core

Item {
    id: root
    property string screenName: ""
    property string arg: ""
    readonly property var c: Config.colors
    implicitWidth: 370
    implicitHeight: col.implicitHeight
    property bool armed: false
    property int confirm: -1
    Timer { interval: 300; running: true; onTriggered: root.armed = true }
    Timer { id: unconfirm; interval: 3000; onTriggered: root.confirm = -1 }
    Component.onCompleted: Power.refresh()
    function press(i) {
        if (!armed) return
        if (i >= 2 && confirm !== i) { confirm = i; unconfirm.restart(); return }
        Ui.close()
        Power.run(Power.actions[i])
    }

    Column {
        id: col
        width: parent.width
        spacing: 8
        Header { width: parent.width; title: "Power"; subtitle: root.confirm >= 0 ? "Click " + Power.actions[root.confirm].label + " again" : "" }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10
            Repeater {
                model: Power.actions
                Rectangle {
                    id: b
                    required property var modelData
                    required property int index
                    readonly property bool hot: root.confirm === index
                    width: 64; height: 64; radius: 22
                    color: hot ? root.c.error : ma.containsMouse ? Qt.alpha(root.c.on_surface, 0.14) : Qt.alpha(root.c.on_surface, 0.07)
                    Behavior on color { ColorAnimation { duration: 110 } }
                    scale: ma.pressed ? 0.92 : 1
                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                    Label { anchors.centerIn: parent; text: String.fromCodePoint(b.modelData.glyph); size: 24; color: b.hot ? root.c.on_error : root.c.on_surface }
                    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.press(b.index) }
                    Tip { show: ma.containsMouse; text: b.modelData.label }
                }
            }
        }
        Section { visible: Power.profiles.length > 0; text: "POWER PROFILE" }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10
            Repeater {
                model: Power.profiles
                IconBtn {
                    required property string modelData
                    width: 44; height: 44
                    glyph: modelData === "performance" ? 0xF04C5 : modelData === "power-saver" ? 0xF032A : 0xF0F86
                    tip: modelData === "power-saver" ? "Power saver" : modelData.charAt(0).toUpperCase() + modelData.slice(1)
                    checked: Power.profile === modelData
                    onClicked: Power.setProfile(modelData)
                }
            }
        }
        Item { width: 1; height: 2 }
    }
}
