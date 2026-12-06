// The summary page of one Pokémon, over the whole face (the window grows a little while it's open), laid out like
// the games' summary in our own style: info rows on the left (Pokédex No., name, type, nature, met, XP), the sprite on
// a platform in the middle with its name plate, the stat hexagon on the right, the evolution line at the bottom.
// The right side has four views: the stats (page 0), IVs/EVs (page 1), the species' base stats (page 2) and the
// Moves (page 3: MoveRow per known move, the selected one's effect below). Pokédex mode (`dexMode`, Shift+Enter in
// the Dex tab): `list` holds species ids, not members; the page shows the species (base stats, catch rate, EV
// yield, its Pokédex entry) with two views, Base (2) and the Learnset (4).
// Keys (Face calls handleKey): Tab / Shift+Tab the view, ←/→ the previous/next of `list`, ↑/↓ the move (Moves) or
// scroll (Learnset), Esc closes. See docs/specs/2026-12-06-party-battles-design.md, "UI".
// See docs/specs/2026-12-06-party-box-design.md, "Summary" and "Met".
import QtQuick
import "dex.js" as Dex
import "party.js" as Party
import "routes.js" as Routes
import "stats.js" as Stats
import "moves.js" as Moves

FocusScope {
    id: sum
    anchors.fill: parent
    property var api: null
    property var dex: ({})
    property string cache: ""
    property var c: api ? api.colors : ({})
    property string font: api ? api.font : ""
    property var list: []              // the members it was opened on (team, or a box in slot order without gaps)
    property int index: 0
    property bool dexMode: false       // list holds species ids (the Dex tab)
    property var caught: []            // species ids, for the Pokédex mode's status row
    property var seen: []
    property var moves: ({})           // moves.json (the Provider's)
    property int page: 0               // 0 stats, 1 IVs and EVs, 2 base stats, 3 moves; 4 the learnset (dex mode)
    readonly property int pages: 4
    readonly property bool listPage: page >= 3
    property int moveSel: 0
    readonly property var known: member && Array.isArray(member.moves) ? member.moves : []
    readonly property var selMove: moveSel >= 0 && moveSel < known.length ? Moves.info(moves, known[moveSel].id) : null
    readonly property var learnRows: info && Array.isArray(info.learn) ? info.learn : []
    readonly property var current: list && index >= 0 && index < list.length ? list[index] : null
    readonly property var member: dexMode ? null : current
    readonly property int species: dexMode ? (current || 0) : member ? member.species : 0
    readonly property bool shown: dexMode ? species > 0 : !!member
    readonly property var info: species && dex && dex[species] ? dex[species] : null
    readonly property var stats: member ? Stats.all(member, dex) : null
    // the hexagon's corners, clockwise from the top like the games
    readonly property var hexKeys: ["hp", "atk", "def", "spe", "spd", "spa"]
    readonly property var hexNames: ({ hp: "HP", atk: "Attack", def: "Defense", spe: "Speed", spd: "Sp. Def", spa: "Sp. Atk" })
    readonly property var effect: member ? Stats.natureEffect(member.nature) : ({ up: "", down: "" })
    signal closed()

    // theme
    readonly property color cOn: c.on_surface || "#e1e2e8"
    readonly property color cSub: c.on_surface_variant || "#c3c7cf"
    readonly property color cPrimary: c.primary || "#aec9eb"
    readonly property color cUp: "#ff8a80"                       // the games mark the raised stat red …
    readonly property color cDown: "#82b1ff"                     // … and the lowered one blue
    readonly property color cType: info && info.types && info.types.length ? Dex.typeColor(info.types[0]) : cPrimary
    readonly property color cRow: c.surface_container_high || "#272a2f"
    readonly property color cLabel: Qt.tint(cRow, Qt.alpha(cPrimary, 0.14))

    function handleKey(event) {
        const k = event.key
        if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
            const back = k === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier)
            if (dexMode) page = page === 2 ? 4 : 2
            else page = (page + (back ? pages - 1 : 1)) % pages
            return true
        }
        if ((k === Qt.Key_Up || k === Qt.Key_Down) && page === 3 && known.length) {
            moveSel = (moveSel + (k === Qt.Key_Up ? known.length - 1 : 1)) % known.length
            return true
        }
        if ((k === Qt.Key_Up || k === Qt.Key_Down) && page === 4) {
            learnList.currentIndex = Math.max(0, Math.min(learnRows.length - 1, learnList.currentIndex + (k === Qt.Key_Up ? -1 : 1)))
            return true
        }
        if (k === Qt.Key_Left || k === Qt.Key_Right) {
            const n = list ? list.length : 0
            if (n > 0) index = (index + (k === Qt.Key_Left ? n - 1 : 1)) % n
            return true
        }
        if (k === Qt.Key_Escape) { closed(); return true }
        return false
    }
    Keys.onPressed: event => { event.accepted = handleKey(event) }

    // ---- texts ----
    function lineText() {
        const stages = Dex.line(dex, species)
        if (stages.length < 2) return "Doesn't evolve"
        // "Pichu → Pikachu Lv 20 (friendship) → Raichu Lv 30 (Thunder Stone)"; a stage of many branches lists names only.
        return stages.map((st, i) => !i ? Dex.name(dex, st[0].id)
                          : st.length > 3 ? st.map(s => Dex.name(dex, s.id)).join(", ")
                          : st.map(s => Dex.name(dex, s.id) + " " + Dex.howText(s)).join(" / ")).join("  →  ")
    }
    function toNext() {
        if (!member || member.level >= 100) return 0
        return Math.max(0, Party.levelCost(member.level) - member.xp)
    }
    function xpFrac() {
        if (!member || member.level >= 100) return 1
        const need = Party.levelCost(member.level)
        return need > 0 ? Math.max(0, Math.min(1, member.xp / need)) : 0
    }
    function natureNote() {
        if (!effect.up) return "no stat changes"
        return "▲ " + Stats.SHORT[effect.up] + "  ▼ " + Stats.SHORT[effect.down]
    }
    function routeName(id) {
        const r = Routes.route(id)
        return r ? r.name : String(id || "a route")
    }
    function metText() {
        if (!member) return ""
        const m = member.met
        if (!m || !m.how) return "Before records · " + member.joined
        let t
        if (m.how === "caught") t = "Caught · " + routeName(m.route) + " · Lv " + m.level
        else if (m.how === "hatched") t = "Hatched · " + routeName(m.route)
        else if (m.how === "bought") t = "Pokémart · Lv " + m.level
        else if (m.how === "starter") t = "First Pokémon"
        else if (m.how === "joined") t = "Joined · Lv " + m.level
        else if (m.how === "cheat") t = "Test cheat"
        else t = "Joined"
        return t + " · " + (m.date || member.joined)
    }
    function total(o) {
        let t = 0
        for (const k of Stats.KEYS) t += (o && o[k]) || 0
        return t
    }
    // How full each corner is: a stat against a strong Pokémon at this level (base 180, top IV and EV, no nature).
    function statFracs() {
        if (!stats || !member) return []
        return hexKeys.map(k => stats[k] / Math.max(1, Stats.stat(k, 180, Stats.IV_MAX, 252, member.level, "Hardy")))
    }
    function baseOf(k) { return info && Array.isArray(info.stats) ? info.stats[Stats.KEYS.indexOf(k)] || 0 : 0 }
    function baseFracs() { return info && Array.isArray(info.stats) ? hexKeys.map(k => baseOf(k) / 200) : [] }
    function baseTotal() { return info && Array.isArray(info.stats) ? info.stats.reduce((a, b) => a + b, 0) : 0 }
    function evYieldText() {
        const y = info && info.evYield
        if (!y) return ""
        const parts = Stats.KEYS.filter(k => y[k]).map(k => y[k] + " " + Stats.SHORT[k])
        return parts.length ? parts.join(", ") : "none"
    }
    function statusText() {
        if (caught.indexOf(species) >= 0) return "Caught"
        if (seen.indexOf(species) >= 0) return "Seen"
        return "Not seen yet"
    }
    function ivFracs() { return member ? hexKeys.map(k => ((member.ivs && member.ivs[k]) || 0) / Stats.IV_MAX) : [] }
    function evFracs() { return member ? hexKeys.map(k => ((member.evs && member.evs[k]) || 0) / 252) : [] }
    function hexNumbers() {
        if (!shown) return []
        if (page === 2 || dexMode) return info && Array.isArray(info.stats) ? hexKeys.map(k => String(baseOf(k))) : hexKeys.map(() => "")
        if (page === 1) return hexKeys.map(k => ((member.ivs && member.ivs[k]) || 0) + " · " + ((member.evs && member.evs[k]) || 0))
        if (!stats) return hexKeys.map(() => "")
        return hexKeys.map(k => k === "hp" ? hpNow() + " / " + stats.hp : String(stats[k]))
    }
    // HP now, from the stored share (missing = full)
    function hpNow() {
        if (!stats || !member) return 0
        const share = typeof member.hp === "number" ? member.hp : 1
        return share <= 0 ? 0 : Math.max(1, Math.ceil(stats.hp * share - 1e-9))
    }
    function statusName(code) {
        return ({ brn: "Burned", psn: "Poisoned", tox: "Badly poisoned", par: "Paralyzed", slp: "Asleep", frz: "Frozen" })[code] || "Healthy"
    }
    function hexColors() {
        return hexKeys.map(k => !dexMode && page === 0 && k === effect.up ? cUp : !dexMode && page === 0 && k === effect.down ? cDown : cOn)
    }

    // quick fade and a growing hexagon when the Pokémon changes
    onIndexChanged: { fade.restart(); hexChart.restart(); moveSel = 0; learnList.currentIndex = 0 }
    onListChanged: { fade.restart(); hexChart.restart() }
    onPageChanged: hexChart.restart()
    onDexModeChanged: page = dexMode ? 2 : 0
    onVisibleChanged: if (visible) { fade.restart(); hexChart.restart() }
    NumberAnimation { id: fade; target: body; property: "opacity"; from: 0; to: 1; duration: 140; easing.type: Easing.OutQuad }

    // No card of its own: the face hides under it and the panel's glass shows through.
    Item {
        anchors.fill: parent
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true }   // nothing reaches the face below
        // a soft wash of the first type's colour behind everything
        Rectangle {
            anchors.fill: parent
            opacity: 0.10
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: sum.info && sum.info.types ? Dex.typeColor(sum.info.types[0]) : "transparent" }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    // ---- header ----
    Item {
        id: header
        anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 20; rightMargin: 20; topMargin: 14 }
        height: 26
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: (sum.dexMode ? "Pokédex" : "Summary") + (sum.list && sum.list.length > 1 ? "   " + (sum.index + 1) + " / " + sum.list.length : "")
            font.family: sum.font
            font.pixelSize: 13
            font.weight: Font.DemiBold
            color: sum.cSub
        }
        Text {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: sum.dexMode ? "←/→ Pokémon · Tab base / learnset · Esc back" : "←/→ Pokémon · Tab stats / IVs·EVs / base / moves · ↑↓ move · Esc back"
            font.family: sum.font
            font.pixelSize: 11
            color: sum.cSub
            opacity: 0.7
        }
    }

    Item {
        id: body
        anchors { left: parent.left; right: parent.right; top: header.bottom; bottom: parent.bottom
                  leftMargin: 20; rightMargin: 20; topMargin: 10; bottomMargin: 16 }

        Text {
            anchors.centerIn: parent
            visible: !sum.shown
            text: "No Pokémon here"
            font.family: sum.font
            font.pixelSize: 13
            color: sum.cSub
        }

        // ---- left: info rows ----
        Column {
            id: infoCol
            visible: sum.shown
            width: 270
            anchors { left: parent.left; top: parent.top }
            spacing: 6

            component InfoRow: Rectangle {
                id: ir
                property string label: ""
                property string value: ""
                property string note: ""
                default property alias extra: slot.data
                width: infoCol.width
                height: 34
                radius: 10
                color: sum.cRow
                Rectangle {
                    id: lbl
                    width: 104
                    height: parent.height
                    radius: 10
                    color: sum.cLabel
                    Rectangle { anchors.right: parent.right; width: 10; height: parent.height; color: sum.cLabel }   // square right edge
                    Text {
                        anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                        text: ir.label
                        font.family: sum.font
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: sum.cPrimary
                    }
                }
                Item {
                    id: slot
                    anchors { left: lbl.right; right: parent.right; leftMargin: 10; rightMargin: 12; top: parent.top; bottom: parent.bottom }
                    Column {
                        visible: ir.value !== "" || ir.note !== ""
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        width: parent.width
                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignRight
                            elide: Text.ElideLeft
                            visible: ir.value !== ""
                            text: ir.value
                            font.family: sum.font
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            color: sum.cOn
                        }
                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignRight
                            elide: Text.ElideRight
                            visible: ir.note !== ""
                            text: ir.note
                            font.family: sum.font
                            font.pixelSize: 10
                            color: sum.cSub
                        }
                    }
                }
            }

            InfoRow { label: "Pokédex No."; value: sum.shown ? Dex.number(sum.species).slice(1) : "" }
            InfoRow { label: "Name"; value: sum.shown ? Dex.name(sum.dex, sum.species) : "" }
            InfoRow {
                label: "Type"
                TypePills {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    types: sum.info ? sum.info.types : []
                    font: sum.font
                    size: 11
                }
            }
            InfoRow { visible: sum.dexMode; label: "Category"; value: sum.info && sum.info.genus ? sum.info.genus.replace(/ Pokémon$/, "") : "—" }
            InfoRow { visible: sum.dexMode; label: "Catch rate"; value: sum.info && typeof sum.info.captureRate === "number" ? String(sum.info.captureRate) : "—"
                      note: sum.info && (sum.info.legendary || sum.info.mythical) ? (sum.info.mythical ? "Mythical" : "Legendary") : "" }
            InfoRow { visible: sum.dexMode; label: "EV yield"; value: sum.evYieldText() || "—" }
            InfoRow { visible: sum.dexMode; label: "Status"; value: sum.statusText() }
            InfoRow { visible: !sum.dexMode; label: "Nature"; height: 40; value: sum.member ? sum.member.nature : ""; note: sum.member ? sum.natureNote() : "" }
            InfoRow { visible: !sum.dexMode; label: "Met"; height: 40; value: sum.metText().split(" · ").slice(0, -1).join(" · "); note: sum.metText().split(" · ").slice(-1)[0] }
            InfoRow {
                visible: !sum.dexMode
                label: "HP"
                value: sum.stats ? sum.hpNow() + " / " + sum.stats.hp : ""
                note: sum.member && sum.member.fainted ? "Fainted" : sum.member ? sum.statusName(sum.member.status) : ""
                HpBar {
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                    share: shareOf(sum.member)
                    status: sum.member && sum.member.status ? sum.member.status : ""
                    fainted: !!(sum.member && sum.member.fainted)
                    barWidth: 60
                    chip: false
                }
            }
            Item { width: 1; height: 4; visible: !sum.dexMode }
            InfoRow { visible: !sum.dexMode; label: "Exp. Points"; value: sum.member ? String(sum.member.xp) : "" }
            InfoRow {
                visible: !sum.dexMode
                label: "To Next Lv."
                height: 44
                value: sum.member ? (sum.member.level >= 100 ? "Top level" : String(sum.toNext())) : ""
                Rectangle {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 5 }
                    height: 4
                    radius: 2
                    color: Qt.alpha(sum.cSub, 0.2)
                    Rectangle { width: parent.width * sum.xpFrac(); height: parent.height; radius: 2; color: sum.cPrimary }
                }
            }
        }

        // the Pokédex entry, under the info rows
        Rectangle {
            visible: sum.shown && !!sum.info && !!sum.info.text
            anchors { left: infoCol.left; right: infoCol.right; top: infoCol.bottom; topMargin: 10 }
            height: Math.min(entry.implicitHeight + 20, body.height - infoCol.height - 10)
            radius: 10
            color: Qt.alpha(sum.cRow, 0.7)
            clip: true
            Text {
                id: entry
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                wrapMode: Text.Wrap
                text: sum.info && sum.info.text ? sum.info.text : ""
                font.family: sum.font
                font.pixelSize: 11
                lineHeight: 1.15
                color: sum.cSub
            }
        }

        // ---- right: the hexagon ----
        Item {
            id: hexSide
            visible: sum.shown
            width: 290
            anchors { right: parent.right; top: parent.top; bottom: evoStrip.top; bottomMargin: 10 }
            Row {
                id: hexTabs
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 6
                Repeater {
                    model: sum.dexMode ? ["Base stats", "Learnset"] : ["Stats", "IVs · EVs", "Base", "Moves"]
                    Rectangle {
                        required property string modelData
                        required property int index
                        readonly property int to: sum.dexMode ? [2, 4][index] : index
                        readonly property bool on: to === sum.page
                        width: tl.implicitWidth + 20
                        height: 24
                        radius: 12
                        color: on ? Qt.alpha(sum.cPrimary, 0.22) : tm.containsMouse ? Qt.alpha(sum.cRow, 0.9) : "transparent"
                        Text {
                            id: tl
                            anchors.centerIn: parent
                            text: modelData
                            font.family: sum.font
                            font.pixelSize: 12
                            font.weight: parent.on ? Font.DemiBold : Font.Normal
                            color: parent.on ? sum.cPrimary : sum.cSub
                        }
                        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; onClicked: sum.page = parent.to }
                    }
                }
            }
            HexChart {
                id: hexChart
                visible: !sum.listPage
                anchors { left: parent.left; right: parent.right; top: hexTabs.bottom; bottom: hexFoot.top; topMargin: 4 }
                values: sum.dexMode || sum.page === 2 ? sum.baseFracs() : sum.page === 0 ? sum.statFracs() : sum.ivFracs()
                values2: sum.page === 1 ? sum.evFracs() : []
                labels: sum.hexKeys.map(k => sum.hexNames[k])
                numbers: sum.hexNumbers()
                labelColors: sum.hexColors()
                fill: sum.page === 1 && !sum.dexMode ? sum.cPrimary : sum.cType
                fill2: sum.cType
                ring: sum.cSub
                textColor: sum.cOn
                subColor: sum.cSub
                font: sum.font
            }
            Text {
                anchors.centerIn: hexChart
                width: 150
                visible: !sum.listPage && (sum.page !== 1 || sum.dexMode) && !(sum.info && Array.isArray(sum.info.stats))
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: "Stats need a Pokédex update: click the red bar at the bottom of the party"
                font.family: sum.font
                font.pixelSize: 11
                color: sum.cSub
            }
            Text {
                id: hexFoot
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                text: !sum.shown || sum.listPage ? ""
                      : sum.dexMode || sum.page === 2 ? (sum.baseTotal() ? "Base total " + sum.baseTotal() : "")
                      : sum.page === 0 ? (sum.stats ? "Total " + sum.total(sum.stats) : "")
                      : "IVs " + sum.total(sum.member.ivs) + " / " + (Stats.IV_MAX * 6) + "   ·   EVs " + Stats.evTotal(sum.member.evs) + " / " + Stats.EV_TOTAL
                font.family: sum.font
                font.pixelSize: 12
                color: sum.cSub
                Row {   // legend for the IV/EV view
                    visible: sum.page === 1 && !sum.dexMode
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.top; bottomMargin: 2 }
                    spacing: 10
                    Repeater {
                        model: [{ t: "IV", col: sum.cPrimary }, { t: "EV", col: sum.cType }]
                        Row {
                            required property var modelData
                            spacing: 4
                            Rectangle { width: 8; height: 8; radius: 2; color: modelData.col; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: modelData.t; font.family: sum.font; font.pixelSize: 10; color: sum.cSub }
                        }
                    }
                }
            }

            // ---- page 3: the moves it knows, the selected one's effect ----
            Column {
                id: movesPane
                visible: sum.page === 3 && !sum.dexMode
                anchors { left: parent.left; right: parent.right; top: hexTabs.bottom; topMargin: 12 }
                spacing: 6
                Repeater {
                    model: sum.known
                    MoveRow {
                        required property var modelData
                        required property int index
                        width: movesPane.width
                        mv: Moves.info(sum.moves, modelData.id)
                        moveId: modelData.id
                        ppShare: typeof modelData.pp === "number" ? modelData.pp : 1
                        selected: index === sum.moveSel
                        c: sum.c
                        font: sum.font
                        onClicked: sum.moveSel = index
                    }
                }
                Text {
                    visible: !sum.known.length
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: "No moves yet: they come with the Pokédex top-up (the red bar at the bottom of the party)"
                    font.family: sum.font
                    font.pixelSize: 11
                    color: sum.cSub
                }
                Rectangle {
                    visible: !!sum.selMove && !!sum.selMove.text
                    width: parent.width
                    height: effect.implicitHeight + 20
                    radius: 10
                    color: Qt.alpha(sum.cRow, 0.7)
                    Text {
                        id: effect
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                        wrapMode: Text.Wrap
                        text: sum.selMove && sum.selMove.text ? sum.selMove.text : ""
                        font.family: sum.font
                        font.pixelSize: 11
                        lineHeight: 1.15
                        color: sum.cSub
                    }
                }
            }

            // ---- page 4 (Pokédex): the learnset, level order; level 0 is "on evolution" ----
            ListView {
                id: learnList
                visible: sum.page === 4 && sum.dexMode
                anchors { left: parent.left; right: parent.right; top: hexTabs.bottom; bottom: parent.bottom; topMargin: 12 }
                clip: true
                model: sum.learnRows
                highlightMoveDuration: 0
                boundsBehavior: Flickable.StopAtBounds
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property var mv: Moves.info(sum.moves, modelData[1])
                    width: learnList.width
                    height: 26
                    radius: 6
                    color: index === learnList.currentIndex ? Qt.alpha(sum.cPrimary, 0.16) : "transparent"
                    Text {
                        id: lv
                        x: 8; width: 44
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData[0] === 0 ? "Evo" : "Lv " + modelData[0]
                        font.family: sum.font
                        font.pixelSize: 11
                        color: sum.cSub
                    }
                    Text {
                        anchors { left: lv.right; right: kind.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                        elide: Text.ElideRight
                        text: parent.mv ? parent.mv.name : "move #" + modelData[1]
                        font.family: sum.font
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: sum.cOn
                    }
                    Text {
                        id: kind
                        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: !parent.mv ? "" : parent.mv.type.charAt(0).toUpperCase() + parent.mv.type.slice(1)
                              + (parent.mv.power ? " · " + parent.mv.power : "")
                        font.family: sum.font
                        font.pixelSize: 11
                        color: parent.mv ? Dex.typeColor(parent.mv.type) : sum.cSub
                    }
                }
                Text {
                    anchors.centerIn: parent
                    visible: !sum.learnRows.length
                    text: "No learnset: the Pokédex needs its top-up"
                    font.family: sum.font
                    font.pixelSize: 11
                    color: sum.cSub
                }
            }
        }

        // ---- middle: sprite on a platform, the name plate ----
        Item {
            id: stage
            visible: sum.shown
            anchors { left: infoCol.right; right: hexSide.left; top: parent.top; bottom: evoStrip.top; leftMargin: 10; rightMargin: 10; bottomMargin: 10 }
            Rectangle {   // the platform
                id: platform
                width: Math.min(parent.width - 30, 200)
                height: 30
                radius: height / 2
                anchors { horizontalCenter: parent.horizontalCenter; bottom: plate.top; bottomMargin: 18 }
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.alpha(sum.cType, 0.30) }
                    GradientStop { position: 1.0; color: Qt.alpha(sum.cType, 0.06) }
                }
            }
            PokeSprite {
                width: 200; height: 200
                anchors { horizontalCenter: parent.horizontalCenter; bottom: platform.verticalCenter; bottomMargin: -8 }
                cache: sum.cache
                species: sum.species
                shiny: !!(sum.member && sum.member.shiny)
                playing: true
                glyphColor: sum.cSub
                glyphFont: sum.api ? sum.api.monoFont : glyphFont
            }
            Rectangle {
                id: plate
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 56
                radius: 14
                color: sum.cRow
                Column {
                    anchors { left: parent.left; leftMargin: 14; right: lvText.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    spacing: 1
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: sum.dexMode ? Dex.name(sum.dex, sum.species)
                              : sum.member ? (sum.member.shiny ? "✨ " : "") + Party.displayName(sum.member, sum.dex) : ""
                        font.family: sum.font
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                        color: sum.cOn
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: sum.member && sum.member.waiting ? "Ready to evolve"
                              : sum.info && sum.info.genus ? sum.info.genus : ""
                        visible: text !== ""
                        font.family: sum.font
                        font.pixelSize: 11
                        font.weight: sum.member && sum.member.waiting ? Font.DemiBold : Font.Normal
                        color: sum.member && sum.member.waiting ? (sum.c.tertiary || "#d6bee4") : sum.cSub
                    }
                }
                Text {
                    id: lvText
                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                    text: sum.dexMode ? Dex.number(sum.species) : sum.member ? "Lv " + sum.member.level : ""
                    font.family: sum.font
                    font.pixelSize: 16
                    font.weight: Font.Bold
                    color: sum.cOn
                }
            }
        }

        // ---- bottom: the evolution line ----
        Rectangle {
            id: evoStrip
            visible: sum.shown
            anchors { left: infoCol.right; right: parent.right; bottom: parent.bottom; leftMargin: 10 }
            height: 34
            radius: 10
            color: Qt.alpha(sum.cRow, 0.7)
            Text {
                anchors { left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12; verticalCenter: parent.verticalCenter }
                elide: Text.ElideRight
                text: sum.info ? "Evolution   " + sum.lineText() : ""
                font.family: sum.font
                font.pixelSize: 11
                color: sum.cSub
            }
        }
    }
}
