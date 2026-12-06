// The party face: Team, Box, Bag, Dex, Map, Battle, Log and Saves tabs, the trainer's rank, badges and streak on top, the
// sync status below. Every change goes through the Provider (api.provider("party")), which owns and saves the state.
// Keys (docs/specs/2026-12-05-party-idle-design.md): arrows move, Shift+←/→ moves a card, L leader, N nickname,
// B box, X Exp. Share, C Rare Candy, D release (twice), R sync, S summary, Enter evolve / buy, Ctrl+Tab or
// Ctrl+1..8 switch tabs, Esc closes. The Box tab (BoxTab.qml) gets keys first: arrows, Enter pick up / place,
// Ctrl+←/→ box, W wallpaper (docs/specs/2026-12-06-party-box-design.md). Team cards drag to reorder.
// While the summary (Summary.qml) or the match view (Match.qml) is open it gets every key. Bag, Map, Battle, Log and
// Saves keep their own keys; Battle and Log open the match view on a stored fight (openMatch).
// Without a team only Dex and Saves open (an empty test save can always switch back).
// arg: a tab name ("bag", "map", "battle", "log", "box", "dex", "saves"), "dex:<id>", "team:<uid>", "box:<uid>".
import QtQuick
import Quickshell.Io
import "../../core"
import "../../lib/keys.js" as Kb
import "party.js" as Party
import "box.js" as Box
import "dex.js" as Dex
import "shop.js" as Shop
import "idle.js" as Idle

FocusScope {
    id: face
    property var api: null
    property string arg: ""
    readonly property var pv: api ? api.provider("party") : null
    readonly property var c: api ? api.colors : ({})
    readonly property string font: api ? api.font : ""
    readonly property string mono: api ? api.monoFont : "JetBrainsMono Nerd Font"
    readonly property var st: pv ? pv.state : null
    readonly property var dex: pv ? pv.dex : ({})
    readonly property bool hasDex: !!pv && pv.hasDex
    readonly property bool over: summary.visible || match.visible     // a page over the face: the summary or a match
    implicitWidth: over ? 860 : 720                  // which grows the window a little
    implicitHeight: over ? 580 : 520
    focus: true

    readonly property var tabs: ["Team", "Box", "Bag", "Dex", "Map", "Battle", "Log", "Saves"]
    property int tab: 0
    readonly property string tn: tabs[tab]
    readonly property int dexTab: 3
    readonly property int savesTab: 7
    property int releasing: 0                  // uid asked to release once (D again confirms)
    property int sel: 0                        // the card on Team / Box
    property int renaming: 0                   // uid being renamed, 0 = none
    property var chooser: null                 // { uid, options: [{ to, level, how }], i } while picking an evolution
    property string flash: ""                  // an error from the last action, shown for a few seconds
    property string filter: ""                 // the Pokédex filter (from the bar)

    readonly property var list: !st ? [] : tn === "Team" ? st.team : tn === "Box" ? Box.members(st) : []
    readonly property var cur: tn === "Box" ? boxTab.current : sel >= 0 && sel < list.length ? list[sel] : null
    readonly property bool choosing: !st                    // no save yet: pick the first Pokémon

    Component.onCompleted: {
        const a = (arg || "").toLowerCase()
        const name = a.split(":")[0]
        const named = tabs.findIndex(t => t.toLowerCase() === name || (name === "pokedex" && t === "Dex"))
        if (name === "saves") tab = savesTab
        else if (!st || name === "dex") {
            tab = dexTab
            if (a.indexOf("dex:") === 0) dexList.startAt = Number(a.slice(4))
        } else if (named >= 0) tab = named
        const uid = Number(a.split(":")[1])
        if (st && uid && tn === "Team") sel = Math.max(0, list.findIndex(m => m.uid === uid))
        if (st && uid && tn === "Box") {
            const f = Party.find(st, uid)
            if (f && f.where === "box") { boxTab.box = f.box; boxTab.area = "box"; boxTab.slot = f.slot }
        }
        if (pv) pv.onFaceOpened()
    }
    onListChanged: if (tn === "Team" && sel >= list.length) sel = Math.max(0, list.length - 1)
    // The first Pokémon just joined: show the team.
    property bool hadState: !!st
    // A save went away (reset, or a switch to an empty one): only Dex and Saves stay open.
    onStChanged: {
        if (!st) { hadState = false; if (tab !== savesTab) tab = dexTab; return }
        if (!hadState) { hadState = true; flash = ""; if (tab !== savesTab) setTab(0) }
    }

    function say(err) { if (err) { flash = err; flashTimer.restart() } }

    // Team drag to reorder: points in `content` coordinates; dragGrab is where the card was grabbed.
    property int dragUid: 0
    property point dragPt: Qt.point(0, 0)
    property point dragGrab: Qt.point(0, 0)
    function teamDragStart(m, i, p, grab) {
        if (!m) return
        sel = i; dragUid = m.uid; dragPt = p; dragGrab = grab
        face.forceActiveFocus()
    }
    function teamDragEnd(p) {
        const uid = dragUid
        dragUid = 0
        if (!uid || !st) return
        const q = teamGrid.mapFromItem(content, p.x, p.y)
        const cell = teamGrid.childAt(q.x, q.y)
        if (!cell || cell.index === undefined) return
        const j = Math.min(cell.index, st.team.length - 1)
        const f = Party.find(st, uid)
        if (!f || f.where !== "team" || f.index === j) return
        const err = pv.act("move", uid, { where: "team", index: j })
        if (!err) sel = j
        say(err)
    }
    Timer { id: flashTimer; interval: 4000; onTriggered: face.flash = "" }
    function setTab(t) {
        tab = (t + tabs.length) % tabs.length
        if (!st && tab !== savesTab) tab = dexTab
        sel = 0
        renaming = 0
        releasing = 0
        chooser = null
        boxTab.carrying = 0
        if (tab !== dexTab) face.forceActiveFocus()
    }
    // The summary page over the face, on `l` (the team, or every boxed member in box order) at `uid`.
    function openSummary(l, uid) {
        if (!l || !l.length) return
        summary.dexMode = false
        summary.list = l
        summary.index = Math.max(0, l.findIndex(m => m.uid === uid))
        summary.page = 0
        summary.visible = true
        face.forceActiveFocus()
    }
    // The same page for a Pokédex species (Shift+Enter in the Dex tab): base stats, catch rate, its entry.
    function openDexSummary(ids, species) {
        if (!ids || !ids.length || !species) return
        summary.dexMode = true
        summary.list = ids
        summary.index = Math.max(0, ids.indexOf(species))
        summary.page = 2
        summary.visible = true
    }
    // The match view on a stored fight (the fights file keeps the newest 50 wild and 20 gym fights).
    function openMatch(id) {
        const f = pv ? pv.fightById(id) : null
        if (!f) { say("That fight's log is gone: only the newest are kept"); return }
        match.open(f)
    }
    function closeMatch() {
        if (tn === "Box") boxTab.forceActiveFocus(); else if (tab !== dexTab) face.forceActiveFocus()
    }
    function closeSummary() {
        summary.visible = false
        if (tn === "Box") boxTab.forceActiveFocus(); else if (tab !== dexTab) face.forceActiveFocus()
    }
    function pick(species) {
        if (!species || !pv) return
        if (!Dex.canJoin(dex, species)) {
            const e = dex[species]
            say(e && e.from ? Dex.name(dex, species) + " evolves from " + Dex.name(dex, e.from) : "Unknown Pokémon")
            return
        }
        if (!pv.state) { say(pv.start(species) || "Starting…"); return }
        const price = Shop.speciesPrice(dex, species)
        const err = pv.act("buySpecies", species)
        say(err || "Bought " + Dex.name(dex, species) + " for " + pv.money(price))
    }
    // Enter on the current card: choose an evolution (on the Box tab BoxTab picks up and places).
    function enter() {
        if (tab === dexTab) { pick(dexList.current); return }
        if (!cur || tn !== "Team") return
        const options = Party.choices(cur, dex, st.bag)
        if (options.length) chooser = { uid: cur.uid, options: options, i: 0 }
        else say(Party.displayName(cur, dex) + " can't evolve yet")
    }

    // ---- the search bar: nickname while renaming, a filter on the Pokédex ----
    readonly property string barHint: tn === "Saves" && savesTabItem.barHint ? savesTabItem.barHint
                                     : renaming ? "Nickname for " + Party.displayName(memberOf(renaming) || { species: 0, nickname: "" }, dex)
                                                 + " (Enter on empty clears it)"
                                     : tab === dexTab && hasDex ? (choosing ? "Choose your first Pokémon: a name, then Enter" : "Find a Pokémon: a name, then Enter") : ""
    function memberOf(uid) { return st ? Party.at(st, Party.find(st, uid)) : null }
    function barSubmit(text) {
        if (renaming) { say(pv.act("rename", renaming, text)); renaming = 0; face.forceActiveFocus(); return true }
        if (tn === "Saves") return savesTabItem.submit(text)
        if (tab === dexTab) {
            // the same text again (the filter already applied): join the one selected
            if (text.trim() === filter.trim()) pick(dexList.current)
            else filter = text
            return false
        }
        return false
    }
    function barKey(event) { return handleKey(event, true) }
    Keys.onPressed: event => { if (handleKey(event, false)) event.accepted = true }

    function handleKey(e, fromBar) {
        const app = api ? api.settings.keybinds.app : ({})
        const k = e.key
        const shift = e.modifiers & Qt.ShiftModifier
        const plain = !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
        const enterKey = k === Qt.Key_Return || k === Qt.Key_Enter
        if (summary.visible) return summary.handleKey(e)
        if (match.visible) return match.handleKey(e)
        if (Kb.matches(app.nextTab, e)) { setTab(tab + 1); return true }
        if (Kb.matches(app.prevTab, e)) { setTab(tab - 1); return true }
        if ((e.modifiers & Qt.ControlModifier) && k >= Qt.Key_1 && k <= Qt.Key_8 && (st || k === Qt.Key_4 || k === Qt.Key_8)) { setTab(k - Qt.Key_1); return true }

        if (chooser) {
            const n = chooser.options.length
            if (k === Qt.Key_Left || k === Qt.Key_Up) chooser = Object.assign({}, chooser, { i: (chooser.i + n - 1) % n })
            else if (k === Qt.Key_Right || k === Qt.Key_Down) chooser = Object.assign({}, chooser, { i: (chooser.i + 1) % n })
            else if (enterKey) { say(pv.act("evolve", chooser.uid, chooser.options[chooser.i].to)); chooser = null }
            else if (k === Qt.Key_Escape) chooser = null
            return true                                   // nothing else while choosing
        }
        if (renaming) {
            if (k === Qt.Key_Escape) { renaming = 0; face.forceActiveFocus(); return true }
            if (enterKey) { say(pv.act("rename", renaming, "")); renaming = 0; face.forceActiveFocus(); return true }   // empty Enter clears
            return false                                  // typing goes to the bar
        }
        if (!hasDex) {
            if (enterKey && pv) { pv.fetchData(); return true }
            return false
        }
        if (tn === "Bag") return plain || shift ? bagTab.handleKey(k, shift) : false
        if (tn === "Map") return mapTab.handleKey(k, shift, plain)
        if (tn === "Battle") return plain || shift ? battleTab.handleKey(k, shift) : false
        if (tn === "Log") return plain ? logTab.handleKey(k) : false
        if (tn === "Saves") {
            if (k === Qt.Key_Escape && savesTabItem.confirm) { savesTabItem.confirm = ""; return true }
            return plain ? savesTabItem.handleKey(k) : false
        }
        if (tab === dexTab) {
            if (k === Qt.Key_Up) { dexList.move(-1); return true }
            if (k === Qt.Key_Down) { dexList.move(1); return true }
            if (k === Qt.Key_PageUp) { dexList.move(-8); return true }
            if (k === Qt.Key_PageDown) { dexList.move(8); return true }
            if (enterKey && shift) { openDexSummary(dexList.ids, dexList.current); return true }
            if (enterKey) { pick(dexList.current); return true }
            return false                                  // letters filter
        }
        const n = list.length
        if (tn === "Box") {
            if (boxTab.handleKey(e)) { releasing = 0; return true }
            if (enterKey) return true                     // Enter on an empty slot: nothing to pick up
        } else {
            const cols = 3
            if (!shift && k === Qt.Key_Left) { sel = Math.max(0, sel - 1); return true }
            if (!shift && k === Qt.Key_Right) { sel = Math.min(n - 1, sel + 1); return true }
            if (k === Qt.Key_Up) { if (sel - cols >= 0) sel -= cols; return true }
            if (k === Qt.Key_Down) { if (sel + cols < n) sel += cols; return true }
            if (enterKey) { enter(); return true }
        }
        if (!cur) return false
        if (tn === "Team" && shift && (k === Qt.Key_Left || k === Qt.Key_Right)) {
            const d = k === Qt.Key_Left ? -1 : 1
            const err = pv.act("moveSlot", cur.uid, d)
            if (!err) sel = Math.max(0, Math.min(n - 1, sel + d))
            say(err)
            return true
        }
        if (!plain) return false
        if (k !== Qt.Key_D) releasing = 0
        if (k === Qt.Key_L && tn === "Team") { say(pv.act("makeLeader", cur.uid)); sel = 0; return true }
        if (k === Qt.Key_N) { renaming = cur.uid; return true }
        if (k === Qt.Key_B) { say(tn === "Team" ? pv.act("toBox", cur.uid, boxTab.box) : pv.act("fromBox", cur.uid)); return true }
        if (k === Qt.Key_S && tn === "Team") { openSummary(st.team, cur.uid); return true }
        if (k === Qt.Key_C) {
            const err = pv.act("candy", cur.uid)
            say(err || Party.displayName(memberOf(cur.uid) || cur, dex) + " ate a Rare Candy")
            return true
        }
        if (k === Qt.Key_D) {
            if (releasing !== cur.uid) { releasing = cur.uid; say("D again lets " + Party.displayName(cur, dex) + " go for " + pv.money(cur.level * 10)); return true }
            releasing = 0
            const nm = Party.displayName(cur, dex)
            const err = pv.act("release", cur.uid)
            say(err || nm + " was let go. Bye, " + nm + "!")
            return true
        }
        if (k === Qt.Key_X) { say(pv.act("setExpShare", !st.expShare)); return true }
        if (k === Qt.Key_R) { pv.syncNow(); return true }
        return false
    }

    // Testing without simulated keys: qs -c spotlight ipc call partyface key Right | shift+Left | Return | N ...
    IpcHandler {
        target: "partyface"
        function key(name: string): string {
            const parts = name.split("+")
            const k = parts.pop()
            const named = { Left: Qt.Key_Left, Right: Qt.Key_Right, Up: Qt.Key_Up, Down: Qt.Key_Down, Return: Qt.Key_Return,
                            Escape: Qt.Key_Escape, Tab: Qt.Key_Tab, Space: Qt.Key_Space }
            let mods = 0
            if (parts.indexOf("shift") >= 0) mods |= Qt.ShiftModifier
            if (parts.indexOf("ctrl") >= 0) mods |= Qt.ControlModifier
            const code = named[k] !== undefined ? named[k] : k.toUpperCase().charCodeAt(0)
            const used = face.handleKey({ key: code, modifiers: mods, text: k.length === 1 ? k : "" }, false)
            return JSON.stringify({ used: used, tab: face.tab, sel: face.sel, renaming: face.renaming, flash: face.flash,
                                    box: boxTab.box, area: boxTab.area, slot: boxTab.slot, carrying: boxTab.carrying,
                                    current: face.cur ? face.cur.uid : 0,
                                    summary: summary.visible ? { page: summary.page, uid: summary.member ? summary.member.uid : 0 } : null,
                                    match: match.visible ? { step: match.step, of: match.turns.length, paused: match.paused, speed: match.speed } : null,
                                    battleView: battleTab.view,
                                    chooser: face.chooser ? face.chooser.options.map(o => o.to)[face.chooser.i] : null,
                                    team: face.st ? face.st.team.map(m => face.pv.name(m)) : [] })
        }
        function submit(text: string): bool { return face.barSubmit(text) }
    }

    // ---- header: tabs · rank, badges, streak ----
    Item {
        id: header
        visible: !face.over                 // the summary or a match replaces the face, on the same glass
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
        height: 32
        Row {
            spacing: 6
            anchors.verticalCenter: parent.verticalCenter
            Repeater {
                model: face.tabs
                Rectangle {
                    required property string modelData
                    required property int index
                    readonly property bool on: face.tab === index
                    visible: face.st || index === face.dexTab || index === face.savesTab
                    width: tl.implicitWidth + 18; height: 28; radius: 14
                    color: on ? Qt.alpha(face.c.primary || "#aec9eb", 0.22) : tp.containsMouse ? Qt.alpha(face.c.surface_container_high || "#272a2f", 0.9) : "transparent"
                    Text {
                        id: tl
                        anchors.centerIn: parent
                        text: modelData === "Box" && face.st && Box.count(face.st) ? "Box " + Box.count(face.st)
                              : modelData === "Log" && face.st && Idle.summary(face.st) ? "Log •" : modelData
                        font.family: face.font
                        font.pixelSize: 13
                        font.weight: parent.on ? Font.DemiBold : Font.Normal
                        color: parent.on ? (face.c.primary || "#aec9eb") : (face.c.on_surface_variant || "#c3c6cf")
                    }
                    Press { id: tp; onClicked: face.setTab(index) }
                }
            }
        }
        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 14
            // the test save, with or without a team
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                visible: !!face.pv && face.pv.isTest
                width: testTag.implicitWidth + 14; height: 18; radius: 9
                color: Qt.alpha(face.c.tertiary || "#d8bde3", 0.25)
                Text {
                    id: testTag
                    anchors.centerIn: parent
                    text: "TEST"
                    font.family: face.font
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: face.c.tertiary || "#d8bde3"
                }
            }
            Text {
                visible: !!face.st
                anchors.verticalCenter: parent.verticalCenter
                text: face.st ? Party.rank(Party.teamLevel(face.st)) : ""
                font.family: face.font
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: face.c.on_surface || "#e2e2e9"
            }
            Row {
                visible: !!face.st
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Repeater {
                    model: 8                        // one per gym (routes.js)
                    Rectangle {
                        required property int index
                        readonly property bool got: !!face.st && index < face.st.badges.length
                        width: 10; height: 10; radius: 5
                        color: got ? (face.c.tertiary || "#d8bde3") : "transparent"
                        border.width: 1
                        border.color: got ? color : Qt.alpha(face.c.outline || "#8d9199", 0.6)
                    }
                }
            }
            Text {
                visible: !!face.st
                anchors.verticalCenter: parent.verticalCenter
                text: "\u{F0238} " + (face.pv ? face.pv.streak : 0)
                font.family: face.mono
                font.pixelSize: 13
                color: face.pv && face.pv.streak ? "#EE8130" : (face.c.on_surface_variant || "#c3c6cf")
            }
        }
    }

    // ---- content ----
    Item {
        id: content
        visible: !face.over                 // the summary or a match replaces the face, on the same glass
        anchors { left: parent.left; right: parent.right; top: header.bottom; bottom: status.top; margins: 16 }

        // No Pokédex yet: the download.
        Column {
            anchors.centerIn: parent
            visible: !face.hasDex
            spacing: 10
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "\u{F041D}"
                font.family: face.mono
                font.pixelSize: 56
                color: face.c.on_surface_variant || "#c3c6cf"
                opacity: 0.6
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Pokémon data isn't downloaded (~60 MB)"
                font.family: face.font
                font.pixelSize: 16
                font.weight: Font.DemiBold
                color: face.c.on_surface || "#e2e2e9"
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: face.pv && face.pv.fetching ? face.pv.fetchLine : (face.pv && face.pv.fetchLine ? face.pv.fetchLine + " · " : "") + "Enter downloads it from PokéAPI"
                font.family: face.font
                font.pixelSize: 13
                color: face.c.on_surface_variant || "#c3c6cf"
            }
        }

        // Team: 3 × 2, empty slots dashed. A card drags onto another to take its place.
        Grid {
            id: teamGrid
            anchors.horizontalCenter: parent.horizontalCenter
            visible: face.hasDex && face.tn === "Team" && !!face.st
            columns: 3
            spacing: 10
            Repeater {
                model: 6
                Item {
                    required property int index
                    readonly property var m: face.st && index < face.st.team.length ? face.st.team[index] : null
                    width: (content.width - 20) / 3
                    height: (content.height - 10) / 2
                    MemberCard {
                        anchors.fill: parent
                        visible: !!parent.m
                        api: face.api
                        member: parent.m
                        dex: face.dex
                        cache: face.pv ? face.pv.cache : ""
                        leader: parent.index === 0
                        selected: face.sel === parent.index
                        opacity: face.dragUid && face.dragUid === (parent.m ? parent.m.uid : -1) ? 0.35 : 1
                        onClicked: { face.sel = parent.index; face.forceActiveFocus() }
                        onActivated: { face.sel = parent.index; face.openSummary(face.st.team, parent.m.uid) }
                        onDragStarted: (x, y) => face.teamDragStart(parent.m, parent.index, mapToItem(content, x, y), Qt.point(x, y))
                        onDragMoved: (x, y) => face.dragPt = mapToItem(content, x, y)
                        onDragEnded: (x, y) => face.teamDragEnd(mapToItem(content, x, y))
                        onDragCanceled: face.dragUid = 0
                    }
                    Rectangle {
                        anchors.fill: parent
                        visible: !parent.m
                        radius: 14
                        color: "transparent"
                        border.width: 1
                        border.color: Qt.alpha(face.c.outline || "#8d9199", 0.3)
                        Text {
                            anchors.centerIn: parent
                            text: "Empty"
                            font.family: face.font
                            font.pixelSize: 12
                            color: Qt.alpha(face.c.on_surface_variant || "#c3c6cf", 0.5)
                        }
                    }
                }
            }
        }

        // the faded copy of a team card being dragged
        MemberCard {
            visible: !!face.dragUid
            enabled: false
            z: 5
            width: (content.width - 20) / 3
            height: (content.height - 10) / 2
            x: face.dragPt.x - face.dragGrab.x
            y: face.dragPt.y - face.dragGrab.y
            opacity: 0.7
            api: face.api
            member: face.dragUid ? face.memberOf(face.dragUid) : null
            dex: face.dex
            cache: face.pv ? face.pv.cache : ""
            selected: true
        }

        // Box: 32 boxes of 30 like the games' PC, the team strip below; drag and drop or Enter to move.
        BoxTab {
            id: boxTab
            anchors.fill: parent
            visible: face.hasDex && face.tn === "Box" && !!face.st
            api: face.api
            state: face.st
            dex: face.dex
            cache: face.pv ? face.pv.cache : ""
            c: face.c
            font: face.font
            onMoveRequested: (uid, target) => face.say(face.pv.act("move", uid, target))
            onWallRequested: (box, wall) => face.say(face.pv.act("wall", box, wall))
            onSummaryRequested: uid => face.openSummary(Box.members(face.st), uid)
        }

        DexList {
            id: dexList
            anchors.fill: parent
            visible: face.hasDex && face.tab === face.dexTab
            api: face.api
            party: face.pv
            filter: face.filter
            joinableOnly: face.choosing
            price: id => Shop.speciesPrice(face.dex, id)
            onActivated: species => face.pick(species)
        }
        BagTab {
            id: bagTab
            anchors.fill: parent
            visible: face.hasDex && face.tn === "Bag" && !!face.st
            api: face.api
            pv: face.pv
            onSaid: err => face.say(err)
        }
        MapTab {
            id: mapTab
            anchors.fill: parent
            visible: face.hasDex && face.tn === "Map" && !!face.st
            api: face.api
            pv: face.pv
            onSaid: err => face.say(err)
        }
        BattleTab {
            id: battleTab
            anchors.fill: parent
            visible: face.hasDex && face.tn === "Battle" && !!face.st
            api: face.api
            pv: face.pv
            onSaid: err => face.say(err)
            onWatch: id => face.openMatch(id)
        }
        LogTab {
            id: logTab
            anchors.fill: parent
            visible: face.hasDex && face.tn === "Log" && !!face.st
            api: face.api
            pv: face.pv
            onWatch: id => face.openMatch(id)
        }
        SavesTab {
            id: savesTabItem
            anchors.fill: parent
            visible: face.hasDex && face.tn === "Saves"
            api: face.api
            pv: face.pv
            onSaid: err => face.say(err)
        }
        // An old Pokédex without catch rates or base stats: click to top it up.
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 30
            radius: 10
            visible: !!face.pv && face.pv.needsTopUp && face.hasDex
            color: Qt.alpha(face.c.error_container || "#93000a", 0.85)
            Text {
                anchors.centerIn: parent
                text: face.pv.fetching ? face.pv.fetchLine : "The Pokédex needs catch rates and base stats. Click to top it up"
                font.family: face.font
                font.pixelSize: 12
                color: face.c.on_error_container || "#ffdad6"
            }
            Press { onClicked: face.pv.fetchData() }
        }

        // Picking one of several evolutions (Eevee).
        Rectangle {
            anchors.fill: parent
            visible: !!face.chooser
            radius: 14
            color: Qt.alpha(face.c.surface || "#111318", 0.94)
            Column {
                anchors.centerIn: parent
                spacing: 14
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: face.chooser ? "What should " + Party.displayName(face.memberOf(face.chooser.uid) || { species: 0, nickname: "" }, face.dex) + " evolve into?" : ""
                    font.family: face.font
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    color: face.c.on_surface || "#e2e2e9"
                }
                Flow {
                    width: Math.min(content.width - 40, (face.chooser ? face.chooser.options.length : 1) * 118)
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8
                    Repeater {
                        model: face.chooser ? face.chooser.options : []
                        Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool on: face.chooser && face.chooser.i === index
                            width: 110; height: 120; radius: 12
                            color: on ? Qt.alpha(face.c.primary || "#aec9eb", 0.2) : Qt.alpha(face.c.surface_container || "#1d2024", 0.8)
                            border.width: on ? 2 : 0
                            border.color: face.c.primary || "#aec9eb"
                            Column {
                                anchors.centerIn: parent
                                spacing: 4
                                PokeSprite {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 64; height: 64
                                    cache: face.pv ? face.pv.cache : ""
                                    species: modelData.to
                                    playing: on
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: Dex.name(face.dex, modelData.to)
                                    font.family: face.font
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    color: face.c.on_surface || "#e2e2e9"
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.how && modelData.how !== "level" ? modelData.how.replace(/-/g, " ") : ""
                                    font.family: face.font
                                    font.pixelSize: 10
                                    color: face.c.on_surface_variant || "#c3c6cf"
                                }
                            }
                            Press {
                                onClicked: face.chooser = Object.assign({}, face.chooser, { i: index })
                                onDoubleClicked: { face.say(face.pv.act("evolve", face.chooser.uid, modelData.to)); face.chooser = null }
                            }
                        }
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "←/→ pick · Enter evolves · Esc not now"
                    font.family: face.font
                    font.pixelSize: 11
                    color: face.c.on_surface_variant || "#c3c6cf"
                }
            }
        }
    }

    // ---- status: sync state, or the last error, or what the keys do ----
    Item {
        id: status
        visible: !face.over                 // the summary or a match replaces the face, on the same glass
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 16; rightMargin: 16; bottomMargin: 10 }
        height: 22
        Text {
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            width: parent.width - (hints.visible ? hints.implicitWidth + 16 : 0)
            elide: Text.ElideRight
            text: face.flash || (face.pv ? face.pv.syncText : "") || (face.choosing && face.hasDex && face.tn !== "Saves" ? "Your first Pokémon gets XP from your GitHub contributions, starting now" : "")
            font.family: face.font
            font.pixelSize: 12
            color: face.flash || (face.st && face.st.lastError) ? (face.c.error || "#ffb4ab") : (face.c.on_surface_variant || "#c3c6cf")
        }
        Text {
            id: hints
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            visible: !face.flash                      // the long Box hint makes room for an error
            text: !face.hasDex ? "" : face.tn === "Team" ? "⇧←→ move · L leader · N name · C candy · B box · X share · Enter evolve · S summary · drag to reorder"
                  : face.tn === "Box" ? "Enter pick up / place · drag to move · ←→ past the edge or Ctrl+←→ box · W wallpaper · S summary · N name · C candy · D release"
                  : face.tn === "Bag" ? "Enter buy · ⇧Enter buy 5"
                  : face.tn === "Map" ? "Enter walk here · R catch rule"
                  : face.tn === "Battle" ? (battleTab.view === "gyms" ? "Enter pre-match · T tactics · W watch the last fight" : "Esc back")
                  : face.tn === "Log" ? "↑↓ move · Enter or click ▶ watches a fight"
                  : face.tn === "Saves" ? "Enter choose · type then Enter for cheats"
                  : face.choosing ? "Enter chooses · ⇧Enter details" : "Enter buys · ⇧Enter details"
            font.family: face.font
            font.pixelSize: 11
            color: Qt.alpha(face.c.on_surface_variant || "#c3c6cf", 0.7)
        }
    }

    // ---- the summary page, over everything (S, or a double click) ----
    Summary {
        id: summary
        visible: false
        z: 10
        api: face.api
        dex: face.dex
        cache: face.pv ? face.pv.cache : ""
        moves: face.pv ? face.pv.moves : ({})
        caught: face.st ? face.st.caught : []
        seen: face.st ? face.st.seen : []
        onClosed: face.closeSummary()
    }

    // ---- the match view, over everything (a fight from the Battle or Log tab) ----
    Match {
        id: match
        visible: false
        z: 10
        api: face.api
        pv: face.pv
        onClosed: face.closeMatch()
    }
}
