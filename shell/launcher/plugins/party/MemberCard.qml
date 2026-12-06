// One team or box member: sprite, name, level with an XP bar, types and nature. The leader has a ring in the
// accent colour, a member waiting to evolve says so, shinies get a ✨. Click selects, double click activates.
import QtQuick
import "../../core"
import "party.js" as Party

Rectangle {
    id: card
    property var api: null
    property var member: null
    property var dex: ({})
    property string cache: ""
    property bool leader: false
    property bool selected: false
    property bool compact: false             // the box: smaller, no nature line
    signal clicked()
    signal activated()
    readonly property var c: api ? api.colors : ({})
    readonly property string font: api ? api.font : ""
    readonly property var info: member && dex[member.species] ? dex[member.species] : null
    readonly property real progress: !member || member.level >= 100 ? 1 : member.xp / Party.levelCost(member.level)

    radius: 14
    color: press.containsMouse || selected ? Qt.alpha(c.surface_container_high || "#272a2f", 0.95)
                                            : Qt.alpha(c.surface_container || "#1d2024", 0.7)
    border.width: selected ? 2 : leader ? 1.5 : 0
    border.color: selected ? (c.primary || "#aec9eb") : Qt.alpha(c.primary || "#aec9eb", 0.6)

    Column {
        anchors { fill: parent; margins: card.compact ? 8 : 12 }
        spacing: card.compact ? 2 : 4
        PokeSprite {
            anchors.horizontalCenter: parent.horizontalCenter
            width: card.compact ? 56 : 80; height: width
            cache: card.cache
            species: card.member ? card.member.species : 0
            shiny: !!(card.member && card.member.shiny)
            playing: card.selected || press.containsMouse
            glyphColor: card.c.on_surface_variant || "#888888"
            glyphFont: card.api ? card.api.monoFont : glyphFont
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: !card.member ? "" : (card.member.shiny ? "✨ " : "") + Party.displayName(card.member, card.dex)
            font.family: card.font
            font.pixelSize: card.compact ? 12 : 14
            font.weight: Font.DemiBold
            color: card.c.on_surface || "#e2e2e9"
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: card.member ? "Lv " + card.member.level : ""
                font.family: card.font
                font.pixelSize: 11
                color: card.c.on_surface_variant || "#c3c6cf"
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: card.compact ? 50 : 70; height: 4; radius: 2
                color: Qt.alpha(card.c.outline || "#8d9199", 0.35)
                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, card.progress)); height: parent.height; radius: 2
                    color: card.c.primary || "#aec9eb"
                }
            }
        }
        TypePills {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !card.compact && !!card.info
            types: card.info ? card.info.types : []
            font: card.font
            size: 10
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            visible: !card.compact || card.member && card.member.waiting
            text: !card.member ? "" : card.member.waiting ? "Ready to evolve" : card.member.nature + (card.leader ? " · leader" : "")
            font.family: card.font
            font.pixelSize: 11
            font.weight: card.member && card.member.waiting ? Font.DemiBold : Font.Normal
            color: card.member && card.member.waiting ? (card.c.tertiary || "#d8bde3") : (card.c.on_surface_variant || "#c3c6cf")
        }
    }
    Press {
        id: press
        onClicked: card.clicked()
        onDoubleClicked: card.activated()
    }
}
