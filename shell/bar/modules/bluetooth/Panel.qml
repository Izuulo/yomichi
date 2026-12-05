// Bluetooth dropdown (Plasma's Bluetooth applet): power switch, connected and paired devices (click = connect /
// disconnect, battery shown), and while the dropdown is open it scans, listing new devices to pair.
// Right click a paired device = forget it.
import QtQuick
import Quickshell
import qs.services
import qs.core
import Quickshell.Bluetooth

Item {
    id: root
    property string screenName: ""
    property string arg: ""
    readonly property var c: Config.colors
    implicitWidth: 360
    implicitHeight: col.implicitHeight
    Component.onCompleted: Bt.scan(true)
    Component.onDestruction: Bt.scan(false)

    component Device: ListRow {
        id: d
        required property var modelData
        width: col.width
        glyph: Bt.glyph(modelData)
        title: modelData.name || modelData.address
        subtitle: modelData.pairing ? "Pairing…" : modelData.state === BluetoothDeviceState.Connecting ? "Connecting…"
                : modelData.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…"
                : modelData.connected ? "Connected" + (modelData.batteryAvailable ? " · " + Math.round(modelData.battery * 100) + "% battery" : "")
                : modelData.paired ? "Paired" : "Click to pair"
        active: modelData.connected
        onClicked: Bt.toggle(modelData)
        onRightClicked: if (modelData.paired) modelData.forget()
        Label { visible: d.modelData.connected && d.modelData.batteryAvailable; anchors.verticalCenter: parent.verticalCenter
                text: String.fromCodePoint(Bt.battGlyph(d.modelData.battery)); size: 16; color: d.c.on_surface_variant }
        IconBtn { visible: d.modelData.paired; width: 30; height: 30; anchors.verticalCenter: parent.verticalCenter
                  glyph: d.modelData.connected ? 0xF0337 : 0xF0339; danger: d.modelData.connected
                  tip: d.modelData.connected ? "Disconnect" : "Connect"; onClicked: Bt.toggle(d.modelData) }
    }

    Column {
        id: col
        width: parent.width
        spacing: 4
        Header {
            width: parent.width
            title: "Bluetooth"
            subtitle: !Bt.present ? "No adapter" : !Bt.on ? "Off" : Bt.adapter.discovering ? "Searching for devices…" : Bt.connected.length + " connected"
            IconBtn { visible: Bt.present; glyph: Bt.on ? 0xF00AF : 0xF00B2; checked: Bt.on; tip: Bt.on ? "Turn off" : "Turn on"; onClicked: Bt.setOn(!Bt.on) }
        }
        Section { text: "DEVICES"; visible: Bt.on && Bt.paired.length > 0 }
        Repeater { model: Bt.on ? Bt.paired : []; Device {} }
        Section { text: "AVAILABLE"; visible: Bt.on && Bt.found.length > 0 }
        Repeater { model: Bt.on ? Bt.found.slice(0, 8) : []; Device {} }
        Label { visible: Bt.present && !Bt.on; x: 6; topPadding: 4; text: "Turn Bluetooth on to see devices"; size: 11; font.weight: Font.Normal; color: root.c.on_surface_variant }
    }
}
