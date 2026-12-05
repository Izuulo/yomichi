// Volume dropdown (Plasma's Audio Volume): output and input, each with its device picker, then every app that's
// playing with its own slider. The mute button is the icon left of each slider.
import QtQuick
import Quickshell
import qs.services
import qs.core


Item {
    id: root
    property string screenName: ""
    property string arg: ""
    implicitWidth: 380
    implicitHeight: col.implicitHeight
    property bool pickOut: false
    property bool pickIn: false

    Column {
        id: col
        width: parent.width
        spacing: 4
        Header {
            width: parent.width
            title: "Volume"
            Btn { glyph: 0xF0493; tip: "Mixer"; onClicked: { Ui.close(); Quickshell.execDetached(["pwvucontrol"]) } }
        }

        Section { text: "OUTPUT" }
        VolumeLine { width: parent.width; node: Audio.sink }
        ListRow {
            width: parent.width
            glyph: root.pickOut ? 0xF0143 : 0xF0140
            title: Audio.sinks.length > 1 ? "Output device" : "No other outputs"
            subtitle: Audio.sink ? Audio.sink.description : ""
            clickable: Audio.sinks.length > 1
            onClicked: root.pickOut = !root.pickOut
        }
        Repeater {
            model: root.pickOut ? Audio.sinks : []
            ListRow {
                required property var modelData
                width: col.width
                glyph: Audio.isHeadphones(modelData) ? 0xF02CB : 0xF04C3
                title: modelData.description || modelData.name
                active: Audio.sink === modelData
                onClicked: { Audio.setDefault(modelData); root.pickOut = false }
            }
        }

        Section { text: "INPUT"; visible: !!Audio.source }
        VolumeLine { width: parent.width; node: Audio.source; visible: !!Audio.source }
        ListRow {
            width: parent.width
            visible: Audio.sources.length > 1
            glyph: root.pickIn ? 0xF0143 : 0xF0140
            title: "Input device"
            subtitle: Audio.source ? Audio.source.description : ""
            onClicked: root.pickIn = !root.pickIn
        }
        Repeater {
            model: root.pickIn ? Audio.sources : []
            ListRow {
                required property var modelData
                width: col.width
                glyph: 0xF036C
                title: modelData.description || modelData.name
                active: Audio.source === modelData
                onClicked: { Audio.setDefault(modelData); root.pickIn = false }
            }
        }

        Section { text: "APPLICATIONS"; visible: Audio.streams.length > 0 }
        Repeater {
            model: Audio.streams
            VolumeLine {
                required property var modelData
                width: col.width
                node: modelData
                icon: Audio.appIcon(modelData)
                sub: Audio.streamTitle(modelData)
            }
        }
        Label { visible: Audio.streams.length === 0; x: 6; text: "No apps playing"; size: 11; font.weight: Font.Normal; color: Config.colors.on_surface_variant; topPadding: 4 }
    }
}
