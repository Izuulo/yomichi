import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Effects

// Fuji Dusk: big clock in the sky, frosted login card over the water.
Rectangle {
    id: root
    width: 2560; height: 1440
    color: "#171a25"

    readonly property color accent: config.accent || "#f3b27a"
    readonly property color ink: "#eef2f8"
    readonly property string font: "Noto Sans CJK JP"
    // SDDM draws one copy per monitor; the login UI only belongs on the landscape one.
    readonly property bool showUi: width >= height
    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0

    Image {
        id: bg
        anchors.fill: parent
        source: config.background
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
    }
    // darken the bottom a touch so the card reads on the bright harbor reflections
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.55; color: "transparent" }
            GradientStop { position: 1.0; color: "#99101420" }
        }
    }

    // ---------- clock ----------
    Column {
        visible: showUi
        x: parent.width * 0.06; y: parent.height * 0.09
        spacing: -parent.height * 0.012
        Text {
            id: clock
            font.family: root.font; font.weight: Font.Thin
            font.pixelSize: root.height * 0.15
            color: root.ink
            text: Qt.formatTime(new Date(), "HH:mm")
        }
        Text {
            id: date
            leftPadding: root.height * 0.008
            font.family: root.font; font.weight: Font.Light
            font.pixelSize: root.height * 0.028
            font.letterSpacing: root.height * 0.002
            color: root.ink; opacity: 0.85
            text: jpDate(new Date())
        }
    }
    Timer {
        interval: 1000; running: true; repeat: true
        onTriggered: { const d = new Date(); clock.text = Qt.formatTime(d, "HH:mm"); date.text = jpDate(d) }
    }
    function jpDate(d) {
        const days = ["日", "月", "火", "水", "木", "金", "土"]
        return (d.getMonth() + 1) + "月" + d.getDate() + "日　" + days[d.getDay()] + "曜日"
    }

    // ---------- login card ----------
    // frosted glass: blurred wallpaper, masked to the card's rounded rect
    MultiEffect {
        visible: showUi
        anchors.fill: parent
        source: bg
        blurEnabled: true; blur: 1.0; blurMax: 64; saturation: -0.2
        autoPaddingEnabled: false  // padding would shift the mask off the card
        maskEnabled: true; maskSource: cardMask
    }
    Item {
        id: cardMask
        anchors.fill: parent; visible: false; layer.enabled: true
        Rectangle { x: card.x; y: card.y; width: card.width; height: card.height; radius: card.radius }
    }
    Rectangle {
        id: card
        visible: showUi
        width: root.height * 0.30; height: root.height * 0.15
        x: parent.width * 0.06; y: parent.height * 0.775
        radius: root.height * 0.018
        color: "#7a141b2a"
        border.color: "#33ffffff"; border.width: 1

        Column {
            anchors.centerIn: parent
            width: parent.width * 0.82
            spacing: root.height * 0.012

            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                font.family: root.font; font.weight: Font.Normal
                font.pixelSize: root.height * 0.022
                color: root.ink
                text: userName.text
                MouseArea { anchors.fill: parent; onClicked: userName.visible = !userName.visible }
            }
            TextField {
                id: userName
                visible: false   // click the name above to log in as someone else
                width: parent.width
                // first boot has no lastUser yet: fall back to the first real user (UserModel NameRole = UserRole+1)
                text: userModel.lastUser || userModel.data(userModel.index(0, 0), Qt.UserRole + 1) || ""
                font.family: root.font; font.pixelSize: root.height * 0.016
                color: root.ink; horizontalAlignment: Text.AlignHCenter
                background: Rectangle { color: "#26ffffff"; radius: height / 2 }
                onAccepted: password.forceActiveFocus()
            }
            TextField {
                id: password
                width: parent.width; height: root.height * 0.04
                echoMode: TextInput.Password
                passwordCharacter: "●"
                font.family: root.font; font.pixelSize: root.height * 0.016
                color: root.ink; horizontalAlignment: Text.AlignHCenter
                focus: true
                background: Rectangle {
                    color: "#26ffffff"; radius: height / 2
                    border.width: password.activeFocus ? 1 : 0; border.color: root.accent
                    // own placeholder: Basic style hides it on a focused, centered field
                    Text {
                        anchors.centerIn: parent
                        visible: password.length === 0
                        font: password.font
                        color: keyboard.capsLock ? root.accent : "#80eef2f8"
                        text: keyboard.capsLock ? "Caps Lock is on" : "Password"
                    }
                }
                Keys.onPressed: (e) => { if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { login(); e.accepted = true } }
                transform: Translate { id: nudge }
                SequentialAnimation {
                    id: shake; loops: 2
                    NumberAnimation { target: nudge; property: "x"; to: 10; duration: 40 }
                    NumberAnimation { target: nudge; property: "x"; to: -10; duration: 80 }
                    NumberAnimation { target: nudge; property: "x"; to: 0; duration: 40 }
                }
            }
            Text {
                id: status
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                font.family: root.font; font.pixelSize: root.height * 0.012
                color: root.accent; text: ""
            }
        }
    }

    // ---------- session + power (bottom right) ----------
    Row {
        visible: showUi
        anchors { right: parent.right; bottom: parent.bottom; margins: root.height * 0.03 }
        spacing: root.height * 0.028
        Repeater {
            model: [
                { label: sessionName(), act: () => sessionIndex = (sessionIndex + 1) % sessionModel.rowCount() },
                { label: "Restart", act: () => sddm.reboot() },
                { label: "Shut down", act: () => sddm.powerOff() }
            ]
            Text {
                font.family: root.font; font.pixelSize: root.height * 0.014
                color: hover.hovered ? root.accent : root.ink; opacity: 0.8
                text: modelData.label
                HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: modelData.act() }
            }
        }
    }
    function sessionName() {
        return sessionModel.data(sessionModel.index(sessionIndex, 0), Qt.UserRole + 4) || "Session"
    }

    function login() {
        status.text = ""
        sddm.login(userName.text, password.text, sessionIndex)
    }
    Connections {
        target: sddm
        function onLoginFailed() {
            password.text = ""
            status.text = "Wrong password"
            shake.start()
            password.forceActiveFocus()
        }
    }
    Component.onCompleted: if (showUi) password.forceActiveFocus()
}
