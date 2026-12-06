// The Battle tab: one gym per route. ↑/↓ pick a gym, Enter fights it: three rounds, two wins give the badge (which
// opens the next route); a loss closes the gym for an hour. The right side shows the gym's team and the last fight.
import QtQuick
import "routes.js" as Routes
import "gym.js" as Gym
import "dex.js" as Dex

Item {
    id: bt
    property var api: null
    property var pv: null
    signal said(string err)
    readonly property var c: api ? api.colors : ({})
    readonly property string font: api ? api.font : ""
    readonly property var st: pv ? pv.state : null
    readonly property var dex: pv ? pv.dex : ({})
    // the first gym without a badge
    property int sel: Math.max(0, Routes.ROUTES.findIndex(r => st && st.badges.indexOf(r.id) < 0))
    readonly property var cur: Routes.ROUTES[sel]
    property double now: Date.now()
    Timer { interval: 30000; running: bt.visible; repeat: true; onTriggered: bt.now = Date.now() }
    readonly property var gymTeam: cur ? Gym.gymTeam(dex, cur.id) : []
    readonly property var last: pv && pv.lastBattle && cur && pv.lastBattle.route === cur.id ? pv.lastBattle : null

    function handleKey(k) {
        if (k === Qt.Key_Up) { sel = Math.max(0, sel - 1); return true }
        if (k === Qt.Key_Down) { sel = Math.min(Routes.ROUTES.length - 1, sel + 1); return true }
        if (k === Qt.Key_Return || k === Qt.Key_Enter) { fight(); return true }
        return false
    }
    function fight() {
        const err = pv.act("battle", cur.id)
        now = Date.now()
        if (err) { said(err); return }
        const b = pv.lastBattle
        said(b && b.type === "badge" ? "You won the " + cur.name + " Badge!" : "Lost at the " + cur.name + " Gym. It opens again in an hour.")
    }
    function stateOf(r) {
        if (!st) return ""
        if (st.badges.indexOf(r.id) >= 0) return "won"
        if (r.badges > st.badges.length) return "locked"
        if ((st.gymLock || {})[r.id] > now) return "closed"
        return "open"
    }

    Column {
        id: list
        width: 300
        spacing: 4
        Repeater {
            model: Routes.ROUTES
            Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property string s: bt.stateOf(modelData)
                readonly property bool on: bt.sel === index
                width: list.width - 8
                height: 44
                radius: 10
                color: on ? Qt.alpha(bt.c.primary || "#aec9eb", 0.18) : "transparent"
                opacity: s === "locked" ? 0.45 : 1
                Rectangle {
                    id: badge
                    anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                    width: 14; height: 14; radius: 7
                    color: row.s === "won" ? (bt.c.tertiary || "#d8bde3") : "transparent"
                    border.width: 1
                    border.color: row.s === "won" ? color : Qt.alpha(bt.c.outline || "#8d9199", 0.7)
                }
                Column {
                    anchors { left: badge.right; leftMargin: 12; verticalCenter: parent.verticalCenter }
                    Text {
                        text: row.modelData.name + " Gym"
                        font.family: bt.font
                        font.pixelSize: 14
                        font.weight: row.on ? Font.DemiBold : Font.Normal
                        color: bt.c.on_surface || "#e2e2e9"
                    }
                    Text {
                        text: row.s === "won" ? "Badge won"
                              : row.s === "locked" ? "Needs " + row.modelData.badges + (row.modelData.badges === 1 ? " badge" : " badges")
                              : row.s === "closed" ? "Closed until " + bt.pv.clock(bt.st.gymLock[row.modelData.id])
                              : "Open · " + row.modelData.types[0] + " type"
                        font.family: bt.font
                        font.pixelSize: 11
                        color: row.s === "open" ? (bt.c.primary || "#aec9eb") : (bt.c.on_surface_variant || "#c3c6cf")
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: bt.sel = row.index
                    onDoubleClicked: { bt.sel = row.index; bt.fight() }
                }
            }
        }
    }
    Rectangle { x: list.width + 8; width: 1; height: parent.height; color: Qt.alpha(bt.c.outline || "#8d9199", 0.25) }

    Column {
        x: list.width + 24
        width: parent.width - x
        spacing: 10
        Text {
            text: bt.cur ? bt.cur.name + " Gym" : ""
            font.family: bt.font
            font.pixelSize: 20
            font.weight: Font.DemiBold
            color: bt.c.on_surface || "#e2e2e9"
        }
        Text {
            text: "The gym's team"
            font.family: bt.font
            font.pixelSize: 12
            color: bt.c.on_surface_variant || "#c3c6cf"
        }
        Row {
            spacing: 8
            Repeater {
                model: bt.gymTeam
                Column {
                    required property var modelData
                    readonly property bool known: !!bt.st && (bt.st.seen.indexOf(modelData.species) >= 0 || bt.stateOf(bt.cur) === "won")
                    width: 84
                    PokeSprite {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 56; height: 56
                        cache: bt.pv ? bt.pv.cache : ""
                        species: modelData.species
                        playing: bt.visible
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Dex.name(bt.dex, modelData.species)
                        font.family: bt.font
                        font.pixelSize: 11
                        color: bt.c.on_surface || "#e2e2e9"
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Lv " + modelData.level
                        font.family: bt.font
                        font.pixelSize: 10
                        color: bt.c.on_surface_variant || "#c3c6cf"
                    }
                }
            }
        }
        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Three rounds: your best fresh Pokémon (level × type advantage) meets each of theirs. Two wins take the badge."
            font.family: bt.font
            font.pixelSize: 11
            color: bt.c.on_surface_variant || "#c3c6cf"
        }
        Item { width: 1; height: 4 }
        Text {
            visible: !!bt.last
            text: bt.last ? (bt.last.type === "badge" ? "Last fight: won" : "Last fight: lost") : ""
            font.family: bt.font
            font.pixelSize: 13
            font.weight: Font.DemiBold
            color: bt.last && bt.last.type === "badge" ? (bt.c.tertiary || "#d8bde3") : (bt.c.error || "#ffb4ab")
        }
        Repeater {
            model: bt.last ? bt.last.rounds : []
            Text {
                required property var modelData
                text: (modelData.won ? "✓ " : "✗ ") + Dex.name(bt.dex, modelData.species) + " vs " + Dex.name(bt.dex, modelData.gym)
                      + " Lv " + modelData.level + "  ·  " + Math.round(modelData.chance * 100) + "% odds"
                font.family: bt.font
                font.pixelSize: 12
                color: modelData.won ? (bt.c.on_surface || "#e2e2e9") : (bt.c.on_surface_variant || "#c3c6cf")
            }
        }
    }
}
