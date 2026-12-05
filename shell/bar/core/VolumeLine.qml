// One volume control: a thick slider with the device/app icon inside (click it to mute) and the name in the track.
// `pickable` adds a round chevron button on the right that emits pick() (open the device list).
import QtQuick
import Quickshell
import qs.services
import qs.core

Item {
    id: line
    property var node: null
    property string label: Audio.name(node)
    property string sub: ""
    property string icon: ""                 // app icon name; devices use the glyph
    property bool pickable: false
    property bool picking: false
    property int thickness: 40
    signal pick()
    readonly property bool muted: !!(node && node.audio && node.audio.muted)
    readonly property real vol: node && node.audio ? node.audio.volume : 0
    implicitWidth: 340
    implicitHeight: thickness

    BigSlider {
        width: parent.width - (line.pickable ? line.thickness + 8 : 0)
        height: line.thickness
        value: line.vol
        dim: line.muted
        glyph: line.node && line.node === Audio.source ? (line.muted ? 0xF036D : 0xF036C) : Audio.icon(line.node, line.vol, line.muted).codePointAt(0)
        icon: line.icon && !line.muted ? Quickshell.iconPath(line.icon, "audio-x-generic") : ""
        text: line.label + (line.sub ? " · " + line.sub : "")
        suffix: line.muted ? "muted" : Math.round(line.vol * 100) + "%"
        onMoved: v => Audio.setVolume(line.node, v)
        onIconClicked: Audio.toggleMute(line.node)
    }
    IconBtn {
        visible: line.pickable
        anchors.right: parent.right
        width: line.thickness; height: line.thickness
        glyph: line.picking ? 0xF0143 : 0xF0140
        checked: line.picking
        onClicked: line.pick()
    }
}
