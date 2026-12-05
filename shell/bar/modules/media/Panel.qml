// Media dropdown (Plasma's Media Player): album art, title / artist / album, seek bar with times, previous /
// play-pause / next, the player's volume when it has one, and a switcher when several players are open.
import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Mpris
import qs.services
import qs.core

Item {
    id: root
    property string screenName: ""
    property string arg: ""
    readonly property var c: Config.colors
    readonly property var p: Media.player
    implicitWidth: 380
    implicitHeight: col.implicitHeight

    Timer { interval: 1000; repeat: true; running: !!root.p && root.p.isPlaying; onTriggered: root.p.positionChanged() }
    Component.onCompleted: if (p) p.positionChanged()

    Column {
        id: col
        width: parent.width
        spacing: 10
        Row {
            width: parent.width
            spacing: 14
            ClippingRectangle {
                width: 96; height: 96; radius: 12
                color: Qt.alpha(root.c.surface_container_high, 0.9)
                Image { anchors.fill: parent; source: root.p ? root.p.trackArtUrl : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(192, 192) }
                Label { anchors.centerIn: parent; visible: !root.p || !root.p.trackArtUrl; text: String.fromCodePoint(0xF0386); size: 34; color: root.c.on_surface_variant }
            }
            Column {
                width: parent.width - 110
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Label { width: parent.width; text: root.p ? root.p.trackTitle || "Nothing playing" : "Nothing playing"; size: 15; font.weight: Font.Bold; wrapMode: Text.Wrap; maximumLineCount: 2 }
                Label { width: parent.width; text: root.p ? root.p.trackArtist : ""; size: 12; font.weight: Font.Normal }
                Label { width: parent.width; text: root.p ? root.p.trackAlbum : ""; size: 11; font.weight: Font.Normal; color: root.c.on_surface_variant }
                Label { width: parent.width; text: root.p ? Media.iconFor(root.p) + "  " + root.p.identity : ""; size: 10; color: root.c.on_surface_variant; topPadding: 4 }
            }
        }
        // seek
        Column {
            width: parent.width
            visible: !!root.p && root.p.lengthSupported && root.p.length > 0
            spacing: 0
            Slider {
                width: parent.width
                suffix: ""
                from: 0; to: root.p && root.p.length > 0 ? root.p.length : 1
                value: root.p ? root.p.position : 0
                step: 5
                onMoved: v => { if (root.p && root.p.canSeek) root.p.position = v }
            }
            Item {
                width: parent.width; height: 14
                Label { x: 4; text: Media.time(root.p ? root.p.position : 0); size: 10; font.weight: Font.Normal; color: root.c.on_surface_variant }
                Label { anchors.right: parent.right; anchors.rightMargin: 4; text: Media.time(root.p ? root.p.length : 0); size: 10; font.weight: Font.Normal; color: root.c.on_surface_variant }
            }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 14
            Btn { implicitWidth: 44; implicitHeight: 40; glyph: 0xF04AE; enabled: !!root.p && root.p.canGoPrevious; opacity: enabled ? 1 : 0.4; onClicked: root.p.previous() }
            Btn { implicitWidth: 52; implicitHeight: 40; filled: true; glyph: root.p && root.p.isPlaying ? 0xF03E4 : 0xF040A; enabled: !!root.p && root.p.canTogglePlaying; onClicked: root.p.togglePlaying() }
            Btn { implicitWidth: 44; implicitHeight: 40; glyph: 0xF04AD; enabled: !!root.p && root.p.canGoNext; opacity: enabled ? 1 : 0.4; onClicked: root.p.next() }
        }
        Row {
            width: parent.width
            visible: !!root.p && root.p.volumeSupported && root.p.canControl
            spacing: 8
            Label { width: 24; text: String.fromCodePoint(0xF057E); size: 14; color: root.c.on_surface_variant; anchors.verticalCenter: parent.verticalCenter }
            Slider { width: parent.width - 32; value: root.p ? root.p.volume : 0; onMoved: v => root.p.volume = v }
        }
        // player switcher
        Column {
            width: parent.width
            visible: Media.players.length > 1
            spacing: 2
            Section { text: "PLAYERS" }
            Repeater {
                model: Media.players
                ListRow {
                    required property var modelData
                    width: col.width
                    glyph: Media.glyphFor(modelData)
                    title: modelData.identity
                    subtitle: (modelData.trackTitle || "") + (modelData.trackArtist ? " · " + modelData.trackArtist : "")
                    active: modelData === root.p
                    onClicked: Media.picked = modelData.dbusName
                    Label { visible: modelData.isPlaying; text: String.fromCodePoint(0xF040A); size: 12; color: Config.colors.primary }
                }
            }
        }
    }
}
