// Network dropdown (Plasma's Networks applet): Wi-Fi switch, the current connection with its speed and IP, then
// the networks around (strongest first, known ones marked). Click a network to connect; a secured unknown one asks
// for its password inline. Right click a known network = forget it. "Advanced" opens nmtui.
import QtQuick
import QtQuick.Controls as QQC
import Quickshell
import qs.services
import qs.core
import Quickshell.Networking

Item {
    id: root
    property string screenName: ""
    property string arg: ""
    readonly property var c: Config.colors
    implicitWidth: 380
    implicitHeight: col.implicitHeight
    property var asking: null     // network waiting for a password
    property string failed: ""    // name of the network that last failed
    Component.onCompleted: { Net.detail++; Net.scan(true) }
    Component.onDestruction: { Net.detail--; Net.scan(false) }

    function connectTo(n) {
        failed = ""
        if (n.connected) { n.disconnect(); return }
        if (!n.known && n.security !== WifiSecurityType.Open && n.security !== undefined && n.security !== 0) { asking = n; pw.text = ""; pw.forceActiveFocus(); return }
        n.connect()
    }
    Connections {
        target: root.asking
        ignoreUnknownSignals: true
        function onConnectionFailed(reason) { root.failed = root.asking ? root.asking.name : "" }
    }

    Column {
        id: col
        width: parent.width
        spacing: 4
        Header {
            width: parent.width
            title: "Network"
            IconBtn { glyph: 0xF0493; tip: "Advanced (nmtui)"; onClicked: { Ui.close(); Net.advanced() } }
        }
        Row {
            width: parent.width
            spacing: 8
            Tile {
                width: (parent.width - 8) / 2
                glyph: 0xF0200
                title: "Ethernet"
                subtitle: Net.wiredUp ? (Net.wired && Net.wired.linkSpeed ? Net.wired.linkSpeed + " Mb/s" : "Connected") : "Unplugged"
                on: Net.wiredUp
            }
            Tile {
                width: (parent.width - 8) / 2
                glyph: Net.wifiOn ? 0xF05A9 : 0xF05AA
                title: "Wi-Fi"
                subtitle: !Net.wifiOn ? "Off" : Net.ssid || "Not connected"
                on: Net.wifiOn
                onClicked: Net.setWifi(!Net.wifiOn)
            }
        }
        // current connection: IP, down, up as icon chips
        Row {
            visible: !!Net.active
            width: parent.width
            spacing: 8
            topPadding: 4
            Repeater {
                model: [
                    { g: 0xF0A5F, k: "IP", v: Net.ip || "–", w: 0.42 },
                    { g: 0xF01DA, k: "Down", v: Net.rate(Net.down), w: 0.29 },
                    { g: 0xF0552, k: "Up", v: Net.rate(Net.up), w: 0.29 }
                ]
                Rectangle {
                    required property var modelData
                    width: (col.width - 16) * modelData.w; height: 52; radius: 16
                    color: Qt.alpha(root.c.on_surface, 0.06)
                    Label { x: 12; anchors.verticalCenter: parent.verticalCenter; text: String.fromCodePoint(parent.modelData.g); size: 18; color: root.c.primary }
                    Column {
                        x: 40; width: parent.width - 46
                        anchors.verticalCenter: parent.verticalCenter
                        Label { width: parent.width; text: parent.parent.modelData.k; size: 10; font.weight: Font.Normal; color: root.c.on_surface_variant }
                        Label { width: parent.width; text: parent.parent.modelData.v; size: 12 }
                    }
                }
            }
        }
        Section { text: "WI-FI NETWORKS"; visible: Net.wifiOn && Net.networks.length > 0 }
        Repeater {
            model: Net.wifiOn ? Net.networks.slice(0, 12) : []
            Column {
                id: entry
                required property var modelData
                width: col.width
                ListRow {
                    width: parent.width
                    glyph: Net.bars(entry.modelData.signalStrength)
                    title: entry.modelData.name
                    subtitle: entry.modelData.connected ? "Connected" : entry.modelData.stateChanging ? "Connecting…"
                            : root.failed === entry.modelData.name ? "Couldn't connect" : entry.modelData.known ? "Saved" : ""
                    active: entry.modelData.connected
                    onClicked: root.connectTo(entry.modelData)
                    onRightClicked: if (entry.modelData.known) entry.modelData.forget()
                    Label {
                        visible: entry.modelData.security !== WifiSecurityType.Open
                        text: String.fromCodePoint(0xF033E)
                        size: 12
                        color: root.c.on_surface_variant
                    }
                    IconBtn { visible: entry.modelData.connected; width: 30; height: 30; glyph: 0xF0337; danger: true; tip: "Disconnect"; onClicked: entry.modelData.disconnect() }
                    IconBtn { visible: entry.modelData.known && !entry.modelData.connected; width: 30; height: 30; glyph: 0xF0A7A; danger: true; tip: "Forget"; onClicked: entry.modelData.forget() }
                }
                // inline password
                Row {
                    visible: root.asking === entry.modelData
                    x: 42
                    spacing: 6
                    height: visible ? 40 : 0
                    Rectangle {
                        width: col.width - 42 - 50; height: 32; radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        color: Qt.alpha(root.c.on_surface, 0.10)
                        border.width: 1; border.color: Qt.alpha(root.c.primary, pw.activeFocus ? 0.8 : 0.3)
                        TextInput {
                            id: pw
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: TextInput.Password
                            color: root.c.on_surface
                            font.family: Config.font; font.pixelSize: 13
                            focus: root.asking === entry.modelData
                            onAccepted: if (text) { entry.modelData.connectWithPsk(text); root.asking = null }
                            Keys.onEscapePressed: ev => { root.asking = null; ev.accepted = true }
                            Label { visible: !pw.text; anchors.verticalCenter: parent.verticalCenter; text: "Password"; size: 12; font.weight: Font.Normal; color: root.c.on_surface_variant }
                        }
                    }
                    IconBtn { anchors.verticalCenter: parent.verticalCenter; glyph: 0xF0054; checked: true; tip: "Connect"; onClicked: if (pw.text) { entry.modelData.connectWithPsk(pw.text); root.asking = null } }
                }
            }
        }
        Label { visible: !Net.wifiOn; x: 6; topPadding: 4; text: "Turn Wi-Fi on to see networks"; size: 11; font.weight: Font.Normal; color: root.c.on_surface_variant }
    }
}
