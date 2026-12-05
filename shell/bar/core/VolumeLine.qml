// One volume control: a mute button (the icon), the name, and a slider. Used for devices and apps.
import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.core

Item {
    id: line
    property var node: null
    property string label: Audio.name(node)
    property string sub: ""
    property string icon: ""                 // app icon name; devices use the glyph
    readonly property bool muted: !!(node && node.audio && node.audio.muted)
    readonly property real vol: node && node.audio ? node.audio.volume : 0
    implicitWidth: 340
    implicitHeight: 50

    Rectangle {
        id: muteBtn
        x: 2; anchors.verticalCenter: parent.verticalCenter
        width: 34; height: 34; radius: 10
        color: mb.containsMouse ? Qt.alpha(Config.colors.surface_container_high, 0.9) : "transparent"
        Label {
            anchors.centerIn: parent
            visible: !line.icon || line.muted
            text: Audio.icon(line.node, line.vol, line.muted)
            size: 17
            color: line.muted ? Config.colors.error : Config.colors.on_surface
        }
        IconImage {
            anchors.centerIn: parent
            visible: !!line.icon && !line.muted
            implicitSize: 22
            source: Quickshell.iconPath(line.icon, "audio-x-generic")
        }
        Press { id: mb; hoverScale: 1.06; pressScale: 0.9; onClicked: Audio.toggleMute(line.node) }
    }
    Column {
        x: muteBtn.x + muteBtn.width + 8
        width: parent.width - x
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Label { width: parent.width - 8; text: line.label + (line.sub ? "  ·  " + line.sub : ""); size: 12; font.weight: Font.Normal; color: Config.colors.on_surface_variant }
        Slider {
            width: parent.width
            value: line.vol
            to: 1
            dim: line.muted
            onMoved: v => Audio.setVolume(line.node, v)
        }
    }
}
