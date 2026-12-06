// Notifications dropdown: Do Not Disturb, then the history (newest first), clear all. Opening it marks them read.
// When menubar isn't the notification server (mako is), it says so and offers the switch.
import QtQuick
import Quickshell
import qs.services
import qs.core

Item {
    id: root
    property string screenName: ""
    property string arg: ""
    readonly property var c: Config.colors
    implicitWidth: 400
    implicitHeight: col.implicitHeight
    Component.onCompleted: Notifs.markRead()

    Column {
        id: col
        width: parent.width
        spacing: 6
        Header {
            width: parent.width
            title: "Notifications"
            subtitle: Notifs.dnd ? "Do Not Disturb is on" : Notifs.history.length ? Notifs.history.length + " notifications" : ""
            IconBtn { visible: Notifs.history.length > 0; glyph: 0xF0A7A; danger: true; tip: "Clear all"; onClicked: Notifs.clear() }
            IconBtn { glyph: Notifs.dnd ? 0xF009B : 0xF009A; checked: Notifs.dnd; tip: Notifs.dnd ? "Do Not Disturb is on" : "Do Not Disturb"; onClicked: Notifs.setDnd(!Notifs.dnd) }
        }
        Rectangle {
            visible: !Notifs.shows
            width: parent.width; height: 70; radius: 12
            color: Qt.alpha(root.c.on_surface, 0.06)
            Column {
                anchors.centerIn: parent
                spacing: 6
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: "mako is showing notifications"; size: 12; font.weight: Font.Normal; color: root.c.on_surface_variant }
                Btn { anchors.horizontalCenter: parent.horizontalCenter; text: "Show them here instead"; filled: true; onClicked: Notifs.takeOver() }
            }
        }
        Flickable {
            visible: Notifs.shows
            width: parent.width
            height: Math.min(list.implicitHeight, 560)
            contentHeight: list.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: list
                width: parent.width
                spacing: 6
                Repeater {
                    model: ScriptModel { values: Notifs.history }
                    NotifCard { required property var modelData; width: list.width; entry: modelData }
                }
            }
        }
        Item {
            visible: Notifs.shows && Notifs.history.length === 0
            width: parent.width; height: 90
            Column {
                anchors.centerIn: parent
                spacing: 4
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: String.fromCodePoint(0xF009A); size: 28; color: Qt.alpha(root.c.on_surface_variant, 0.5) }
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: "No notifications"; size: 12; font.weight: Font.Normal; color: root.c.on_surface_variant }
            }
        }
    }
}
