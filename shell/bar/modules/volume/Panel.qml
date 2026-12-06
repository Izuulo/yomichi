// Volume dropdown: thick sliders with the icon inside (click the icon to mute). The chevron next to the output or
// input slider unfolds its device list. Apps that are playing get their own slimmer slider with the app's icon.
import QtQuick
import Quickshell
import qs.services
import qs.core

Item {
    id: root
    property string screenName: ""
    property string arg: ""
    implicitWidth: 360
    implicitHeight: col.implicitHeight
    property bool pickOut: false
    property bool pickIn: false

    component DeviceList: Column {
        id: dl
        property var nodes: []
        property var current: null
        property bool input: false
        signal chosen()
        width: col.width
        spacing: 2
        Repeater {
            model: dl.nodes
            ListRow {
                id: dr
                required property var modelData
                width: dl.width
                glyph: dl.input ? 0xF036C : Audio.isHeadphones(modelData) ? 0xF02CB : 0xF04C3
                title: modelData.description || modelData.name
                active: dl.current === modelData
                Label { visible: dr.active; text: String.fromCodePoint(0xF012C); size: 15; color: Config.colors.primary }
                onClicked: { Audio.setDefault(modelData); dl.chosen() }
            }
        }
    }

    Column {
        id: col
        width: parent.width
        spacing: 8
        Header {
            width: parent.width
            title: "Sound"
            IconBtn { glyph: 0xF0493; tip: "Mixer"; onClicked: { Ui.close(); Quickshell.execDetached(["pwvucontrol"]) } }
        }
        VolumeLine {
            width: parent.width; node: Audio.sink
            pickable: Audio.sinks.length > 1; picking: root.pickOut
            onPick: root.pickOut = !root.pickOut
        }
        DeviceList { visible: root.pickOut; nodes: Audio.sinks; current: Audio.sink; onChosen: root.pickOut = false }
        VolumeLine {
            visible: !!Audio.source
            width: parent.width; node: Audio.source
            pickable: Audio.sources.length > 1; picking: root.pickIn
            onPick: root.pickIn = !root.pickIn
        }
        DeviceList { visible: root.pickIn; input: true; nodes: Audio.sources; current: Audio.source; onChosen: root.pickIn = false }

        Section { text: "APPS"; visible: Audio.streams.length > 0 }
        Repeater {
            model: Audio.streams
            VolumeLine {
                required property var modelData
                width: col.width
                thickness: 32
                node: modelData
                icon: Audio.appIcon(modelData)
                sub: Audio.streamTitle(modelData)
            }
        }
    }
}
