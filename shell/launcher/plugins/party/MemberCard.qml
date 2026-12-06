// One team or box member: sprite, name, level with an XP bar, HP with its status chip (HpBar), types and nature.
// The leader has a ring in the accent colour, a member waiting to evolve says so, shinies get a ✨, a fainted one is
// greyed until it's back at half HP. Click selects, double click activates, a press
// that moves a few pixels becomes a drag (dragStarted / dragMoved / dragEnded, points in the card's coordinates).
import QtQuick
import "../../core"
import "party.js" as Party
import "stats.js" as Stats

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
    signal dragStarted(real x, real y)
    signal dragMoved(real x, real y)
    signal dragEnded(real x, real y)
    signal dragCanceled()
    readonly property var c: api ? api.colors : ({})
    readonly property string font: api ? api.font : ""
    readonly property var info: member && dex[member.species] ? dex[member.species] : null
    readonly property var fx: member ? Stats.natureEffect(member.nature) : null
    readonly property string upText: fx && fx.up ? " · +" + Stats.SHORT[fx.up] : ""
    readonly property bool down: !!member && !!member.fainted
    readonly property real progress: !member || member.level >= 100 ? 1 : member.xp / Party.levelCost(member.level)

    radius: 14
    color: press.containsMouse || selected ? Qt.alpha(c.surface_container_high || "#272a2f", 0.95)
                                            : Qt.alpha(c.surface_container || "#1d2024", 0.7)
    border.width: selected ? 2 : leader ? 1.5 : 0
    border.color: selected ? (c.primary || "#aec9eb") : Qt.alpha(c.primary || "#aec9eb", 0.6)

    Column {
        anchors { fill: parent; margins: card.compact ? 8 : 12 }
        spacing: card.compact ? 2 : 4
        opacity: card.down ? 0.45 : 1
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
        HpBar {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !!card.member
            share: shareOf(card.member)
            status: card.member && card.member.status ? card.member.status : ""
            fainted: card.down
            barWidth: card.compact ? 50 : 70
            font: card.font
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
            text: !card.member ? "" : card.member.waiting ? "Ready to evolve" : card.member.nature + card.upText + (card.leader ? " · leader" : "")
            font.family: card.font
            font.pixelSize: 11
            font.weight: card.member && card.member.waiting ? Font.DemiBold : Font.Normal
            color: card.member && card.member.waiting ? (card.c.tertiary || "#d8bde3") : (card.c.on_surface_variant || "#c3c6cf")
        }
    }
    Press {
        id: press
        preventStealing: true
        property point start
        property bool dragging: false
        property bool dropped: false             // this press became a drag: its release is not a click
        onPressed: mouse => { start = Qt.point(mouse.x, mouse.y); dragging = false; dropped = false }
        onPositionChanged: mouse => {
            if (!pressed || !card.member) return
            if (!dragging && Math.abs(mouse.x - start.x) + Math.abs(mouse.y - start.y) > 6) {
                dragging = true
                dropped = true
                card.dragStarted(start.x, start.y)
            }
            if (dragging) card.dragMoved(mouse.x, mouse.y)
        }
        onReleased: mouse => { if (dragging) { dragging = false; card.dragEnded(mouse.x, mouse.y) } }
        onCanceled: if (dragging) { dragging = false; card.dragCanceled() }
        onClicked: if (!dropped) card.clicked()
        onDoubleClicked: card.activated()
    }
}
