// One notification, used for the popups and the history. Top line: app icon, app name, time, close (on hover).
// Below: summary, body, and the notification's own image as a thumbnail on the right; action buttons fill the width.
// Critical ones get an error-red stripe and tint. Popups show their timeout as a thin bar along the bottom that
// pauses while hovered; click = default action (or close), × = close.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.services

Item {
    id: card
    property var entry: null
    property bool popup: false
    readonly property var c: Config.colors
    readonly property bool critical: !!entry && entry.urgency === NotificationUrgency.Critical
    readonly property bool hovered: hover.containsMouse || x1.containsMouse
    readonly property string body: entry ? entry.body.replace(/<[^>]*>/g, "").trim() : ""
    readonly property var actions: entry && entry.n ? entry.n.actions.filter(a => a.identifier !== "default") : []
    // icon: the app's own (a path or a theme name), else the theme's icon for the app name, else a letter badge
    readonly property string iconSrc: {
        if (!entry) return ""
        const i = entry.icon || ""
        if (i.startsWith("/")) return "file://" + i
        if (i.startsWith("file://") || i.startsWith("image://")) return i
        return (i && Quickshell.iconPath(i, true)) || (entry.app && Quickshell.iconPath(entry.app.toLowerCase(), true)) || ""
    }
    implicitHeight: bg.height

    // popups slide in from the right
    opacity: popup ? 0 : 1
    transform: Translate { id: slide; x: card.popup ? 40 : 0 }
    Component.onCompleted: if (popup) enter.start()
    ParallelAnimation {
        id: enter
        NumberAnimation { target: card; property: "opacity"; to: 1; duration: 220; easing.type: Easing.OutCubic }
        NumberAnimation { target: slide; property: "x"; to: 0; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 0.8 }
    }

    // timeout (popups only; critical ones stay). `remaining` runs 1 → 0 and pauses under the pointer.
    property real remaining: 1
    readonly property int timeout: entry && entry.timeout > 0 ? entry.timeout : 6000
    NumberAnimation on remaining {
        id: countdown
        running: card.popup && !card.critical
        paused: running && card.hovered
        from: 1; to: 0; duration: card.timeout
        onFinished: Notifs.closePopup(card.entry)
    }

    RectangularShadow {
        visible: card.popup
        anchors.fill: bg
        radius: bg.radius
        blur: 18; spread: 0
        offset.y: 4
        color: Qt.alpha("black", 0.35)
    }
    Rectangle {
        id: bg
        width: parent.width
        height: content.implicitHeight + 28
        radius: 18
        color: card.popup ? Qt.alpha(card.c.surface_container, 0.94) : Qt.alpha(card.c.on_surface, hover.containsMouse ? 0.085 : 0.055)
        border.width: 1
        border.color: card.critical ? Qt.alpha(card.c.error, 0.55) : Qt.alpha(card.c.on_surface, card.popup ? 0.10 : 0.06)
        Behavior on color { ColorAnimation { duration: 120 } }
        clip: true

        // critical: red wash and a stripe on the left
        Rectangle { visible: card.critical; anchors.fill: parent; radius: parent.radius; color: Qt.alpha(card.c.error, 0.08) }
        Rectangle { visible: card.critical; x: 6; y: 16; width: 3; height: parent.height - 32; radius: 2; color: card.c.error }

        // timeout bar
        Rectangle {
            visible: card.popup && !card.critical
            anchors { left: parent.left; bottom: parent.bottom; leftMargin: 18; bottomMargin: 6 }
            width: (parent.width - 36) * card.remaining
            height: 2; radius: 1
            color: Qt.alpha(card.c.primary, card.hovered ? 0.35 : 0.7)
        }
    }

    MouseArea {
        id: hover
        anchors.fill: bg
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            const n = card.entry && card.entry.n
            const def = n ? n.actions.find(a => a.identifier === "default") : null
            if (def) Notifs.invoke(card.entry, def)
            else if (card.popup) Notifs.closePopup(card.entry)
        }
    }

    Column {
        id: content
        x: 16; y: 14
        width: card.width - 32
        spacing: 8

        // app line
        Item {
            width: parent.width; height: 20
            Item {
                id: appIcon
                width: 20; height: 20
                IconImage { anchors.fill: parent; visible: card.iconSrc !== ""; source: card.iconSrc; asynchronous: true }
                Rectangle {
                    anchors.fill: parent; radius: 6
                    visible: card.iconSrc === ""
                    color: card.critical ? Qt.alpha(card.c.error, 0.25) : card.c.primary_container
                    Label {
                        anchors.centerIn: parent
                        text: card.critical ? String.fromCodePoint(0xF0026) : (card.entry && card.entry.app ? card.entry.app[0].toUpperCase() : "?")
                        size: card.critical ? 12 : 11
                        font.weight: Font.Bold
                        color: card.critical ? card.c.error : card.c.primary
                    }
                }
            }
            Label {
                anchors { left: appIcon.right; leftMargin: 8; right: close.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                text: (card.entry ? card.entry.app || "Notification" : "") + "  ·  " + (card.entry ? Notifs.ago(card.entry.time, Notifs.now) : "")
                size: 11
                font.weight: Font.Medium
                color: card.critical ? card.c.error : card.c.on_surface_variant
            }
            Rectangle {
                id: close
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: 22; height: 22; radius: 11
                opacity: card.hovered ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 120 } }
                color: x1.containsMouse ? Qt.alpha(card.c.on_surface, 0.16) : Qt.alpha(card.c.on_surface, 0.07)
                Label { anchors.centerIn: parent; text: String.fromCodePoint(0xF0156); size: 12; color: card.c.on_surface }
                MouseArea {
                    id: x1
                    anchors.fill: parent; anchors.margins: -3
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: card.popup ? Notifs.closePopup(card.entry) : Notifs.remove(card.entry)
                }
            }
        }

        // summary + body, image thumbnail on the right
        Item {
            width: parent.width
            height: Math.max(text.implicitHeight, thumb.visible ? thumb.height : 0)
            Column {
                id: text
                width: parent.width - (thumb.visible ? thumb.width + 12 : 0)
                spacing: 3
                Label {
                    width: parent.width
                    text: card.entry ? card.entry.summary : ""
                    size: 14; font.weight: Font.Bold
                    wrapMode: Text.Wrap; maximumLineCount: 2
                }
                Label {
                    width: parent.width
                    visible: card.body !== ""
                    text: card.body
                    size: 12.5; font.weight: Font.Normal
                    lineHeight: 1.15
                    color: card.c.on_surface_variant
                    wrapMode: Text.Wrap; maximumLineCount: card.popup ? 4 : 3
                }
            }
            ClippingRectangle {
                id: thumb
                anchors.right: parent.right
                width: 48; height: 48; radius: 10
                visible: !!card.entry && !!card.entry.image
                color: Qt.alpha(card.c.on_surface, 0.06)
                Image { anchors.fill: parent; source: card.entry && card.entry.image ? card.entry.image : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true }
            }
        }

        // actions, sharing the width
        Row {
            visible: card.actions.length > 0
            width: parent.width
            spacing: 6
            Repeater {
                model: card.actions
                Btn {
                    required property var modelData
                    width: (parent.width - 6 * (card.actions.length - 1)) / card.actions.length
                    text: modelData.text
                    onClicked: Notifs.invoke(card.entry, modelData)
                }
            }
        }
        Item { visible: card.popup && !card.critical; width: 1; height: 2 }   // room for the timeout bar
    }
}
