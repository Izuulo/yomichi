// One notification: app icon/image, app · time, summary, body, action buttons. Used for popups and the history.
import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.services

Rectangle {
    id: card
    property var entry: null
    property bool popup: false
    readonly property var c: Config.colors
    readonly property bool critical: entry && entry.urgency === NotificationUrgency.Critical
    implicitHeight: body.implicitHeight + 24
    radius: 14
    color: popup ? Qt.alpha(c.surface, 0.92) : hover.containsMouse ? Qt.alpha(c.surface_container_high, 0.8) : Qt.alpha(c.surface_container, 0.6)
    border.width: popup || critical ? 1 : 0
    border.color: critical ? c.error : Qt.alpha(c.outline, 0.35)

    Timer {
        running: card.popup && !card.critical && !hover.containsMouse
        interval: card.entry && card.entry.timeout > 0 ? card.entry.timeout : 5000
        onTriggered: Notifs.closePopup(card.entry)
    }
    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        onClicked: {
            const n = card.entry && card.entry.n
            const def = n ? n.actions.find(a => a.identifier === "default") : null
            if (def) Notifs.invoke(card.entry, def)
            else if (card.popup) Notifs.closePopup(card.entry)
        }
    }
    Item {
        id: art
        x: 12; y: 12
        width: 36; height: 36
        IconImage {
            anchors.fill: parent
            visible: !!card.entry && !card.entry.image
            source: card.entry && card.entry.icon ? (card.entry.icon.startsWith("/") ? "file://" + card.entry.icon : Quickshell.iconPath(card.entry.icon, "dialog-information")) : Quickshell.iconPath("dialog-information")
        }
        ClippingRectangle {
            anchors.fill: parent
            radius: 8
            visible: !!card.entry && !!card.entry.image
            color: "transparent"
            Image { anchors.fill: parent; source: card.entry && card.entry.image ? card.entry.image : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true }
        }
    }
    Column {
        id: body
        x: art.x + art.width + 12
        y: 12
        width: card.width - x - 36
        spacing: 3
        Label { width: parent.width; text: (card.entry ? card.entry.app : "") + (card.entry ? "  ·  " + Notifs.ago(card.entry.time) : ""); size: 10; font.weight: Font.Normal; color: card.c.on_surface_variant }
        Label { width: parent.width; text: card.entry ? card.entry.summary : ""; size: 13; wrapMode: Text.Wrap; maximumLineCount: 2 }
        Label { width: parent.width; visible: text !== ""; text: card.entry ? card.entry.body.replace(/<[^>]*>/g, "") : ""; size: 12; font.weight: Font.Normal; color: card.c.on_surface_variant; wrapMode: Text.Wrap; maximumLineCount: card.popup ? 4 : 3 }
        Row {
            spacing: 6
            topPadding: 4
            visible: !!(card.entry && card.entry.n) && acts.count > 0
            Repeater {
                id: acts
                model: card.entry && card.entry.n ? card.entry.n.actions.filter(a => a.identifier !== "default") : []
                Btn { required property var modelData; text: modelData.text; onClicked: Notifs.invoke(card.entry, modelData) }
            }
        }
    }
    Label {
        anchors { right: parent.right; rightMargin: 12; top: parent.top; topMargin: 10 }
        text: String.fromCodePoint(0xF0156)
        size: 14
        color: x1.containsMouse ? card.c.on_surface : card.c.on_surface_variant
        visible: hover.containsMouse || x1.containsMouse
        MouseArea { id: x1; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: card.popup ? Notifs.closePopup(card.entry) : Notifs.remove(card.entry) }
    }
}
