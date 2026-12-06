// The pre-match screen (Enter on a gym in the Battle tab): your lineup, in order, with HP, types and moves, against
// the gym's three. The team is healed fully at the gym's door, so the HP shown is what it walks in with now.
// Enter fights (decided and saved at once; the match view opens on it), T tactics, Esc back.
import QtQuick
import "tactics.js" as Tactics
import "party.js" as Party
import "moves.js" as Moves
import "dex.js" as Dex

Item {
    id: pm
    property var api: null
    property var pv: null
    property var gym: null                      // the route (Routes.ROUTES entry)
    property var foes: []                       // Gym.gymTeam(dex, gym.id): { species, level }
    readonly property var c: api ? api.colors : ({})
    readonly property string font: api ? api.font : ""
    readonly property var st: pv ? pv.state : null
    readonly property var dex: pv ? pv.dex : ({})
    readonly property var mine: !st ? [] : Tactics.lineup(st).map(uid => st.team.find(m => m.uid === uid)).filter(m => !!m)
    function moveNames(list) { return (list || []).map(x => { const mv = Moves.info(pv ? pv.moves : null, x.id); return mv ? mv.name : "#" + x.id }).join(" · ") }

    component Side: Column {
        id: side
        property string title: ""
        property var rows: []                   // { species, shiny, name, level, member (or null), moves }
        spacing: 6
        Text {
            text: side.title
            font.family: pm.font
            font.pixelSize: 13
            font.weight: Font.DemiBold
            color: pm.c.primary || "#aec9eb"
        }
        Repeater {
            model: side.rows
            Rectangle {
                required property var modelData
                width: side.width
                height: 52
                radius: 10
                color: Qt.alpha(pm.c.surface_container_high || "#272a2f", 0.8)
                opacity: modelData.member && modelData.member.fainted ? 0.5 : 1
                PokeSprite {
                    id: sp
                    anchors { left: parent.left; leftMargin: 6; verticalCenter: parent.verticalCenter }
                    width: 44; height: 44
                    cache: pm.pv ? pm.pv.cache : ""
                    species: modelData.species
                    shiny: !!modelData.shiny
                    playing: pm.visible
                }
                Column {
                    anchors { left: sp.right; leftMargin: 8; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    spacing: 2
                    Row {
                        spacing: 6
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.name + " · Lv " + modelData.level
                            font.family: pm.font
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: pm.c.on_surface || "#e2e2e9"
                        }
                        TypePills {
                            anchors.verticalCenter: parent.verticalCenter
                            types: pm.dex[modelData.species] ? pm.dex[modelData.species].types : []
                            font: pm.font
                            size: 9
                        }
                        HpBar {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !!modelData.member
                            share: shareOf(modelData.member)
                            status: modelData.member && modelData.member.status ? modelData.member.status : ""
                            fainted: !!(modelData.member && modelData.member.fainted)
                            barWidth: 50
                            font: pm.font
                        }
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: pm.moveNames(modelData.moves)
                        font.family: pm.font
                        font.pixelSize: 10
                        color: pm.c.on_surface_variant || "#c3c6cf"
                    }
                }
            }
        }
    }

    Text {
        id: title
        anchors.horizontalCenter: parent.horizontalCenter
        text: pm.gym ? pm.gym.name + " Gym" : ""
        font.family: pm.font
        font.pixelSize: 18
        font.weight: Font.DemiBold
        color: pm.c.on_surface || "#e2e2e9"
    }
    Side {
        id: left
        anchors { left: parent.left; top: title.bottom; topMargin: 10 }
        width: (parent.width - 60) / 2
        title: "Your lineup"
        rows: pm.mine.map(m => ({ species: m.species, shiny: m.shiny, name: Party.displayName(m, pm.dex), level: m.level, member: m, moves: m.moves }))
    }
    Text {
        anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: left.verticalCenter }
        text: "vs"
        font.family: pm.font
        font.pixelSize: 20
        font.weight: Font.Black
        color: pm.c.on_surface_variant || "#c3c6cf"
    }
    Side {
        anchors { right: parent.right; top: title.bottom; topMargin: 10 }
        width: (parent.width - 60) / 2
        title: "The gym's team"
        rows: pm.foes.map(f => ({ species: f.species, shiny: false, name: Dex.name(pm.dex, f.species), level: f.level, member: null,
                                  moves: Moves.initial(pm.dex, f.species, f.level) }))
    }
    Text {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
        text: "Your team is healed at the door · Enter fight · T tactics · Esc back"
        font.family: pm.font
        font.pixelSize: 12
        color: pm.c.on_surface_variant || "#c3c6cf"
    }
}
