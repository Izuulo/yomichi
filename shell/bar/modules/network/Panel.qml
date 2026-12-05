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
            subtitle: Net.wiredUp ? "Wired" + (Net.wired && Net.wired.linkSpeed ? " · " + Net.wired.linkSpeed + " Mb/s" : "")
                    : Net.ssid ? "Connected to " + Net.ssid : Net.wifiOn ? "Not connected" : "Wi-Fi is off"
            Btn { text: "Advanced"; onClicked: { Ui.close(); Net.advanced() } }
            Toggle { checked: Net.wifiOn; onToggled: Net.setWifi(!Net.wifiOn) }
        }
        // current connection details
        Rectangle {
            width: parent.width
            visible: !!Net.active
            height: 56
            radius: 12
            color: Qt.alpha(root.c.surface_container, 0.7)
            Grid {
                anchors.centerIn: parent
                columns: 3
                columnSpacing: 26
                rowSpacing: 2
                Label { text: "IP"; size: 10; color: root.c.on_surface_variant }
                Label { text: String.fromCodePoint(0xF01DA) + " down"; size: 10; color: root.c.on_surface_variant }
                Label { text: String.fromCodePoint(0xF0552) + " up"; size: 10; color: root.c.on_surface_variant }
                Label { text: Net.ip || "–"; size: 12 }
                Label { text: Net.rate(Net.down); size: 12 }
                Label { text: Net.rate(Net.up); size: 12 }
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
                    Btn { visible: entry.modelData.connected; text: "Disconnect"; onClicked: entry.modelData.disconnect() }
                }
                // inline password
                Row {
                    visible: root.asking === entry.modelData
                    x: 42
                    spacing: 6
                    height: visible ? 40 : 0
                    Rectangle {
                        width: col.width - 42 - 90; height: 32; radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        color: Qt.alpha(root.c.surface_container_high, 0.9)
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
                    Btn { anchors.verticalCenter: parent.verticalCenter; text: "Connect"; filled: true; onClicked: if (pw.text) { entry.modelData.connectWithPsk(pw.text); root.asking = null } }
                }
            }
        }
        Label { visible: !Net.wifiOn; x: 6; topPadding: 4; text: "Turn Wi-Fi on to see networks"; size: 11; font.weight: Font.Normal; color: root.c.on_surface_variant }
    }
}
