// The Battle tab's Tactics (T): the team in fighting order as cards, the bench greyed. Per card the style and the
// four moves, a banned move greyed with ⊘. The two team switches at the bottom. Every change saves at once through
// the Provider's tactics:* actions (tactics.js). Keys (BattleTab calls handleKey): ←/→ Pokémon, ⇧←/→ moves it in the
// order, ↑/↓ a move, B bans / allows it, S style, Enter bench / back in, W switch below 0/25/50 %, M bad-matchup
// switch, Esc or T back. See docs/specs/2026-12-06-party-battles-design.md, "Tactics".
import QtQuick
import "../../core"
import "tactics.js" as Tactics
import "party.js" as Party
import "moves.js" as Moves

Item {
    id: tv
    property var api: null
    property var pv: null
    signal said(string err)
    signal back()
    readonly property var c: api ? api.colors : ({})
    readonly property string font: api ? api.font : ""
    readonly property var st: pv ? pv.state : null
    readonly property var t: st ? Tactics.normalize(st) : null
    readonly property var cards: !st || !t ? [] : t.order.map(uid => st.team.find(m => m.uid === uid)).filter(m => !!m)
    property int sel: 0
    property int moveSel: 0
    readonly property var cur: sel >= 0 && sel < cards.length ? cards[sel] : null
    readonly property var styleNames: ({ aggressive: "Aggressive", balanced: "Balanced", support: "Support" })
    onCardsChanged: if (sel >= cards.length) sel = Math.max(0, cards.length - 1)

    function benched(uid) { return !!t && t.bench.indexOf(uid) >= 0 }
    function banned(uid, id) { const p = t ? t.per[uid] : null; return !!p && !!p.ban && p.ban.indexOf(id) >= 0 }
    function styleOf(uid) { const p = t ? t.per[uid] : null; return p && p.style ? p.style : "balanced" }
    function act(fn, a, b) { const err = pv.act(fn, a, b); if (err) said(err); return !err }

    function handleKey(k, shift) {
        if (k === Qt.Key_Escape || k === Qt.Key_T) { back(); return true }
        if (!cur) return false
        const n = cards.length
        if (shift && (k === Qt.Key_Left || k === Qt.Key_Right)) {
            const to = Math.max(0, Math.min(n - 1, sel + (k === Qt.Key_Left ? -1 : 1)))
            if (to !== sel && act("tactics:order", cur.uid, to)) sel = to
            return true
        }
        if (k === Qt.Key_Left) { sel = Math.max(0, sel - 1); moveSel = 0; return true }
        if (k === Qt.Key_Right) { sel = Math.min(n - 1, sel + 1); moveSel = 0; return true }
        const known = cur.moves || []
        if (k === Qt.Key_Up && known.length) { moveSel = (moveSel + known.length - 1) % known.length; return true }
        if (k === Qt.Key_Down && known.length) { moveSel = (moveSel + 1) % known.length; return true }
        if (k === Qt.Key_B && known[moveSel]) { act("tactics:ban", cur.uid, known[moveSel].id); return true }
        if (k === Qt.Key_S) { act("tactics:style", cur.uid, Tactics.nextStyle(styleOf(cur.uid))); return true }
        if (k === Qt.Key_Return || k === Qt.Key_Enter) { act("tactics:bench", cur.uid); return true }
        if (k === Qt.Key_W) { act("tactics:switch", Tactics.SWITCH[(Tactics.SWITCH.indexOf(t.switchBelow) + 1) % Tactics.SWITCH.length], t.switchMatchup); return true }
        if (k === Qt.Key_M) { act("tactics:switch", t.switchBelow, !t.switchMatchup); return true }
        return false
    }

    Text {
        id: title
        text: "Tactics"
        font.family: tv.font
        font.pixelSize: 18
        font.weight: Font.DemiBold
        color: tv.c.on_surface || "#e2e2e9"
    }
    Text {
        anchors { right: parent.right; verticalCenter: title.verticalCenter }
        text: "←→ Pokémon · ⇧←→ order · ↑↓ move · B ban · S style · Enter bench · Esc back"
        font.family: tv.font
        font.pixelSize: 11
        color: Qt.alpha(tv.c.on_surface_variant || "#c3c6cf", 0.8)
    }

    Row {
        id: cardRow
        anchors { left: parent.left; right: parent.right; top: title.bottom; topMargin: 12; bottom: switches.top; bottomMargin: 12 }
        spacing: 8
        Repeater {
            model: tv.cards
            Rectangle {
                id: card
                required property var modelData
                required property int index
                readonly property bool on: index === tv.sel
                readonly property bool out: tv.benched(modelData.uid)
                width: (cardRow.width - 5 * cardRow.spacing) / 6
                height: cardRow.height
                radius: 14
                color: on ? Qt.alpha(tv.c.surface_container_high || "#272a2f", 0.95) : Qt.alpha(tv.c.surface_container || "#1d2024", 0.7)
                border.width: on ? 2 : 0
                border.color: tv.c.primary || "#aec9eb"
                Column {
                    anchors { fill: parent; margins: 8 }
                    spacing: 4
                    opacity: card.out ? 0.4 : 1
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: card.out ? "Bench" : "#" + (tv.t.order.filter(u => !tv.benched(u)).indexOf(card.modelData.uid) + 1)
                        font.family: tv.font
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: tv.c.primary || "#aec9eb"
                    }
                    PokeSprite {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 48; height: 48
                        cache: tv.pv ? tv.pv.cache : ""
                        species: card.modelData.species
                        shiny: !!card.modelData.shiny
                        playing: card.on
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: Party.displayName(card.modelData, tv.pv ? tv.pv.dex : ({})) + " · Lv " + card.modelData.level
                        font.family: tv.font
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: tv.c.on_surface || "#e2e2e9"
                    }
                    HpBar {
                        anchors.horizontalCenter: parent.horizontalCenter
                        share: shareOf(card.modelData)
                        status: card.modelData.status || ""
                        fainted: !!card.modelData.fainted
                        barWidth: 54
                        font: tv.font
                    }
                    Rectangle {   // the style: click cycles it
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: styleText.implicitWidth + 14; height: 20; radius: 10
                        color: Qt.alpha(tv.c.tertiary || "#d8bde3", 0.22)
                        Text {
                            id: styleText
                            anchors.centerIn: parent
                            text: tv.styleNames[tv.styleOf(card.modelData.uid)]
                            font.family: tv.font
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: tv.c.tertiary || "#d8bde3"
                        }
                        Press { onClicked: { tv.sel = card.index; tv.act("tactics:style", card.modelData.uid, Tactics.nextStyle(tv.styleOf(card.modelData.uid))) } }
                    }
                    Repeater {
                        model: card.modelData.moves || []
                        Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool picked: card.on && index === tv.moveSel
                            readonly property bool ban: tv.banned(card.modelData.uid, modelData.id)
                            readonly property var mv: Moves.info(tv.pv ? tv.pv.moves : null, modelData.id)
                            width: parent.width
                            height: 22
                            radius: 6
                            color: picked ? Qt.alpha(tv.c.primary || "#aec9eb", 0.22) : "transparent"
                            Text {
                                anchors { left: parent.left; right: parent.right; leftMargin: 6; rightMargin: 4; verticalCenter: parent.verticalCenter }
                                elide: Text.ElideRight
                                text: (parent.ban ? "⊘ " : "") + (parent.mv ? parent.mv.name : "move #" + modelData.id)
                                font.family: tv.font
                                font.pixelSize: 11
                                font.strikeout: parent.ban
                                color: parent.ban ? (tv.c.on_surface_variant || "#c3c6cf") : (tv.c.on_surface || "#e2e2e9")
                                opacity: parent.ban ? 0.6 : 1
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: { tv.sel = card.index; tv.moveSel = index; tv.act("tactics:ban", card.modelData.uid, modelData.id) }
                            }
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    z: -1
                    onClicked: { tv.sel = card.index; tv.moveSel = 0 }
                    onDoubleClicked: tv.act("tactics:bench", card.modelData.uid)
                }
            }
        }
    }

    Row {
        id: switches
        anchors { left: parent.left; bottom: parent.bottom }
        spacing: 10
        component Toggle: Rectangle {
            id: tg
            property string label: ""
            property bool lit: false
            signal hit()
            width: tgText.implicitWidth + 20; height: 28; radius: 14
            color: lit ? Qt.alpha(tv.c.primary || "#aec9eb", 0.22) : Qt.alpha(tv.c.surface_container_high || "#272a2f", 0.8)
            Text {
                id: tgText
                anchors.centerIn: parent
                text: tg.label
                font.family: tv.font
                font.pixelSize: 12
                color: tg.lit ? (tv.c.primary || "#aec9eb") : (tv.c.on_surface_variant || "#c3c6cf")
            }
            Press { onClicked: tg.hit() }
        }
        Toggle {
            label: "W  Switch out below: " + (!tv.t || !tv.t.switchBelow ? "off" : tv.t.switchBelow + " % HP")
            lit: !!tv.t && tv.t.switchBelow > 0
            onHit: tv.handleKey(Qt.Key_W, false)
        }
        Toggle {
            label: "M  Switch out on a bad matchup: " + (tv.t && tv.t.switchMatchup ? "on" : "off")
            lit: !!tv.t && tv.t.switchMatchup
            onHit: tv.handleKey(Qt.Key_M, false)
        }
    }
}
