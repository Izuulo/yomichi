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
    implicitWidth: 380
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
            spacing: 6
            Repeater {
                model: Power.actions
                Rectangle {
                    id: b
                    required property var modelData
                    required property int index
                    readonly property bool hot: root.confirm === index
                    width: (col.width - 24) / 5; height: 70; radius: 12
                    color: hot ? root.c.error : ma.containsMouse ? Qt.alpha(root.c.surface_container_high, 0.95) : Qt.alpha(root.c.surface_container, 0.8)
                    Behavior on color { ColorAnimation { duration: 110 } }
                    Column {
                        anchors.centerIn: parent
                        spacing: 6
                        Label { anchors.horizontalCenter: parent.horizontalCenter; text: String.fromCodePoint(b.modelData.glyph); size: 20; color: b.hot ? root.c.on_error : root.c.on_surface }
                        Label { anchors.horizontalCenter: parent.horizontalCenter; text: b.modelData.label; size: 11; font.weight: Font.Normal; color: b.hot ? root.c.on_error : root.c.on_surface_variant }
                    }
                    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.press(b.index) }
                }
            }
        }
        Section { visible: Power.profiles.length > 0; text: "Power profile" }
        Row {
            spacing: 6
            Repeater {
                model: Power.profiles
                Btn {
                    required property string modelData
                    glyph: modelData === "performance" ? 0xF04C5 : modelData === "power-saver" ? 0xF032A : 0xF0F86
                    text: modelData === "power-saver" ? "Saver" : modelData.charAt(0).toUpperCase() + modelData.slice(1)
                    checked: Power.profile === modelData
                    onClicked: Power.setProfile(modelData)
                }
            }
        }
        Item { width: 1; height: 2 }
    }
}
