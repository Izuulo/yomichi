// The guide card under the panel (Ctrl+/): sp.guideGroups (lib/guide.js) painted as key chips and text.
// Top: the open face's keys, then Prefixes · In Spotlight · Faces & shortcuts. Below: Desktop (hyprland.lua).
// Rows are hints only; the bar text filters them (shell.qml). Taller than the space left, it scrolls.
import QtQuick

Rectangle {
    id: card
    required property var sp
    required property var api
    property real maxHeight: 600
    readonly property var c: api.colors
    readonly property var groups: sp.guideGroups
    readonly property var spot: groups.filter(g => g.section !== "desktop")
    readonly property var desk: groups.filter(g => g.section === "desktop")
    readonly property int pad: 20

    height: Math.min(content.implicitHeight + 2 * pad, Math.max(120, maxHeight))
    radius: 18
    color: Qt.alpha(c.surface, sp.settings.appearance.panelOpacity)
    border.width: 1
    border.color: Qt.alpha(c.outline, 0.35)
    clip: true

    MouseArea { anchors.fill: parent }   // clicks here must not close Spotlight

    component Chip: Rectangle {
        property string label
        implicitWidth: Math.max(22, t.implicitWidth + 12)
        implicitHeight: 22
        radius: 6
        color: Qt.alpha(card.c.surface_container_high, 0.8)
        border.width: 1
        border.color: Qt.alpha(card.c.outline, 0.45)
        Text {
            id: t
            anchors.centerIn: parent
            text: parent.label
            font.family: card.api.monoFont
            font.pixelSize: 12
            color: card.c.on_surface
        }
    }

    component GroupColumn: Column {
        property var group
        spacing: 6
        Text {
            text: parent.group.title
            font.family: card.api.font
            font.pixelSize: 12
            font.weight: Font.DemiBold
            font.letterSpacing: 0.4
            color: card.c.primary
            bottomPadding: 2
        }
        Repeater {
            model: parent.group.rows
            Item {
                required property var modelData
                width: parent.width
                height: 22
                Row {
                    id: chips
                    spacing: 4
                    Repeater {
                        model: modelData.keys
                        Chip { required property var modelData; label: modelData }
                    }
                }
                Text {
                    anchors { left: chips.right; leftMargin: 10; right: parent.right; verticalCenter: parent.verticalCenter }
                    text: modelData.text
                    elide: Text.ElideRight
                    font.family: card.api.font
                    font.pixelSize: 13
                    color: card.c.on_surface_variant
                }
            }
        }
    }

    component Heading: Text {
        font.family: card.api.font
        font.pixelSize: 11
        font.weight: Font.DemiBold
        font.letterSpacing: 1.2
        font.capitalization: Font.AllUppercase
        color: Qt.alpha(card.c.on_surface_variant, 0.7)
    }

    Flickable {
        anchors { fill: parent; margins: card.pad }
        contentHeight: content.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: content
            width: parent.width
            spacing: 18

            Text {
                visible: card.groups.length === 0
                text: "Nothing matches"
                font.family: card.api.font
                font.pixelSize: 14
                color: card.c.on_surface_variant
            }

            Flow {
                width: parent.width
                visible: card.spot.length > 0
                spacing: 18
                Repeater {
                    model: card.spot
                    GroupColumn {
                        required property var modelData
                        group: modelData
                        width: Math.floor((content.width - 2 * 18) / 3)
                    }
                }
            }

            Rectangle {
                width: parent.width; height: 1
                visible: card.spot.length > 0 && (card.desk.length > 0 || card.sp.hyprUnreadable)
                color: Qt.alpha(card.c.outline, 0.25)
            }

            Heading { text: "Desktop"; visible: card.desk.length > 0 || card.sp.hyprUnreadable }
            Text {
                visible: card.sp.hyprUnreadable
                text: "Can't read hyprland.lua"
                font.family: card.api.font
                font.pixelSize: 13
                color: card.c.error
            }

            Flow {
                width: parent.width
                visible: card.desk.length > 0
                spacing: 18
                Repeater {
                    model: card.desk
                    GroupColumn {
                        required property var modelData
                        group: modelData
                        width: Math.floor((content.width - 18) / 2)
                    }
                }
            }
        }
    }
}
