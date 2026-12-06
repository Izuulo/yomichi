// The party face: Team (six cards), Box and Pokédex tabs, the trainer's rank, badges and streak on top, the sync
// status below. Every change goes through the Provider (api.provider("party")), which owns and saves the state.
// Keys (docs/superpowers/specs/2026-12-05-party-design.md): arrows move, Shift+←/→ moves a card, L leader,
// N nickname, B box, X Exp. Share, R sync, Enter evolve / bring back / join, Ctrl+Tab switches tabs, Esc closes.
// arg: "box", "dex", "dex:<id>", "team:<uid>", "box:<uid>".
import QtQuick
import Quickshell.Io
import "../../core"
import "../../lib/keys.js" as Kb
import "party.js" as Party
import "dex.js" as Dex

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
    implicitWidth: 720
    implicitHeight: 520
    focus: true

    readonly property var tabs: ["Team", "Box", "Pokédex"]
    property int tab: 0
    property int sel: 0                        // the card on Team / Box
    property int renaming: 0                   // uid being renamed, 0 = none
    property var chooser: null                 // { uid, options: [{ to, level, how }], i } while picking an evolution
    property string flash: ""                  // an error from the last action, shown for a few seconds
    property string filter: ""                 // the Pokédex filter (from the bar)

    readonly property var list: !st ? [] : tab === 0 ? st.team : tab === 1 ? st.box : []
    readonly property var cur: sel >= 0 && sel < list.length ? list[sel] : null
    readonly property bool choosing: !st                    // no save yet: pick the first Pokémon

    Component.onCompleted: {
        const a = arg || ""
        if (!st || a.indexOf("dex") === 0) {
            tab = 2
            if (a.indexOf("dex:") === 0) dexList.startAt = Number(a.slice(4))
        } else if (a.indexOf("box") === 0) tab = 1
        const uid = Number(a.split(":")[1])
        if (st && uid && tab < 2) sel = Math.max(0, list.findIndex(m => m.uid === uid))
        if (pv) pv.onFaceOpened()
    }
    onListChanged: if (sel >= list.length) sel = Math.max(0, list.length - 1)
    // The first Pokémon just joined: show the team.
    property bool hadState: !!st
    onStChanged: if (st && !hadState) { hadState = true; flash = ""; setTab(0) }

    function say(err) { if (err) { flash = err; flashTimer.restart() } }
    Timer { id: flashTimer; interval: 4000; onTriggered: face.flash = "" }
    function setTab(t) {
        tab = (t + tabs.length) % tabs.length
        if (!st) tab = 2
        sel = 0
        renaming = 0
        chooser = null
        if (tab !== 2) face.forceActiveFocus()
    }
    function pick(species) {
        if (!species || !pv) return
        if (!Dex.canJoin(dex, species)) {
            const e = dex[species]
            say(e && e.from ? Dex.name(dex, species) + " evolves from " + Dex.name(dex, e.from) : "Unknown Pokémon")
            return
        }
        say(pv.state ? pv.join(species) : pv.start(species) || "Starting…")
    }
    // Enter on the current card: choose an evolution, bring a boxed one back.
    function enter() {
        if (tab === 2) { pick(dexList.current); return }
        if (!cur) return
        if (tab === 1) { say(pv.act("fromBox", cur.uid)); return }
        const options = Party.choices(cur, dex)
        if (cur.waiting && options.length) chooser = { uid: cur.uid, options: options, i: 0 }
    }

    // ---- the search bar: nickname while renaming, a filter on the Pokédex ----
    readonly property string barHint: renaming ? "Nickname for " + Party.displayName(memberOf(renaming) || { species: 0, nickname: "" }, dex)
                                                 + " (Enter on empty clears it)"
                                     : tab === 2 && hasDex ? (choosing ? "Choose your first Pokémon: a name, then Enter" : "Find a Pokémon: a name, then Enter") : ""
    function memberOf(uid) { const f = st ? Party.find(st, uid) : null; return f ? st[f.where][f.index] : null }
    function barSubmit(text) {
        if (renaming) { say(pv.act("rename", renaming, text)); renaming = 0; face.forceActiveFocus(); return true }
        if (tab === 2) {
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
        if (Kb.matches(app.nextTab, e)) { setTab(tab + 1); return true }
        if (Kb.matches(app.prevTab, e)) { setTab(tab - 1); return true }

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
        if (tab === 2) {
            if (k === Qt.Key_Up) { dexList.move(-1); return true }
            if (k === Qt.Key_Down) { dexList.move(1); return true }
            if (k === Qt.Key_PageUp) { dexList.move(-8); return true }
            if (k === Qt.Key_PageDown) { dexList.move(8); return true }
            if (enterKey) { pick(dexList.current); return true }
            return false                                  // letters filter
        }
        const cols = tab === 0 ? 3 : 4
        const n = list.length
        if (!shift && k === Qt.Key_Left) { sel = Math.max(0, sel - 1); return true }
        if (!shift && k === Qt.Key_Right) { sel = Math.min(n - 1, sel + 1); return true }
        if (k === Qt.Key_Up) { if (sel - cols >= 0) sel -= cols; return true }
        if (k === Qt.Key_Down) { if (sel + cols < n) sel += cols; return true }
        if (enterKey) { enter(); return true }
        if (!cur) return false
        if (tab === 0 && shift && (k === Qt.Key_Left || k === Qt.Key_Right)) {
            const d = k === Qt.Key_Left ? -1 : 1
            const err = pv.act("moveSlot", cur.uid, d)
            if (!err) sel = Math.max(0, Math.min(n - 1, sel + d))
            say(err)
            return true
        }
        if (!plain) return false
        if (k === Qt.Key_L && tab === 0) { say(pv.act("makeLeader", cur.uid)); sel = 0; return true }
        if (k === Qt.Key_N) { renaming = cur.uid; return true }
        if (k === Qt.Key_B) { say(pv.act(tab === 0 ? "toBox" : "fromBox", cur.uid)); return true }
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
                            Escape: Qt.Key_Escape, Tab: Qt.Key_Tab }
            let mods = 0
            if (parts.indexOf("shift") >= 0) mods |= Qt.ShiftModifier
            if (parts.indexOf("ctrl") >= 0) mods |= Qt.ControlModifier
            const code = named[k] !== undefined ? named[k] : k.toUpperCase().charCodeAt(0)
            const used = face.handleKey({ key: code, modifiers: mods, text: k.length === 1 ? k : "" }, false)
            return JSON.stringify({ used: used, tab: face.tab, sel: face.sel, renaming: face.renaming, flash: face.flash,
                                    chooser: face.chooser ? face.chooser.options.map(o => o.to)[face.chooser.i] : null,
                                    team: face.st ? face.st.team.map(m => face.pv.name(m)) : [] })
        }
        function submit(text: string): bool { return face.barSubmit(text) }
    }

    // ---- header: tabs · rank, badges, streak ----
    Item {
        id: header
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
                    visible: face.st || index === 2
                    width: tl.implicitWidth + 24; height: 28; radius: 14
                    color: on ? Qt.alpha(face.c.primary || "#aec9eb", 0.22) : tp.containsMouse ? Qt.alpha(face.c.surface_container_high || "#272a2f", 0.9) : "transparent"
                    Text {
                        id: tl
                        anchors.centerIn: parent
                        text: modelData === "Box" && face.st && face.st.box.length ? "Box " + face.st.box.length : modelData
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
            visible: !!face.st
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: face.st ? Party.rank(Party.teamLevel(face.st)) : ""
                font.family: face.font
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: face.c.on_surface || "#e2e2e9"
            }
            Row {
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

        // Team: 3 × 2, empty slots dashed.
        Grid {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: face.hasDex && face.tab === 0 && !!face.st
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
                        onClicked: { face.sel = parent.index; face.forceActiveFocus() }
                        onActivated: { face.sel = parent.index; face.enter() }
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

        // Box: 4 columns.
        GridView {
            id: boxView
            anchors.fill: parent
            visible: face.hasDex && face.tab === 1
            clip: true
            cellWidth: width / 4
            cellHeight: 150
            model: face.st ? face.st.box : []
            currentIndex: face.tab === 1 ? face.sel : -1
            boundsBehavior: Flickable.StopAtBounds
            delegate: Item {
                required property var modelData
                required property int index
                width: boxView.cellWidth; height: boxView.cellHeight
                MemberCard {
                    anchors { fill: parent; margins: 5 }
                    compact: true
                    api: face.api
                    member: parent.modelData
                    dex: face.dex
                    cache: face.pv ? face.pv.cache : ""
                    selected: face.sel === parent.index
                    onClicked: { face.sel = parent.index; face.forceActiveFocus() }
                    onActivated: { face.sel = parent.index; face.enter() }
                }
            }
            Text {
                anchors.centerIn: parent
                visible: boxView.count === 0
                text: "The box is empty. B on the team sends a Pokémon here; a seventh one joins here."
                font.family: face.font
                font.pixelSize: 13
                color: face.c.on_surface_variant || "#c3c6cf"
            }
        }

        DexList {
            id: dexList
            anchors.fill: parent
            visible: face.hasDex && face.tab === 2
            api: face.api
            party: face.pv
            filter: face.filter
            joinableOnly: face.choosing
            onActivated: species => face.pick(species)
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
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 16; rightMargin: 16; bottomMargin: 10 }
        height: 22
        Text {
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            width: parent.width - hints.implicitWidth - 16
            elide: Text.ElideRight
            text: face.flash || (face.pv ? face.pv.syncText : "") || (face.choosing && face.hasDex ? "Your first Pokémon gets XP from your GitHub contributions, starting now" : "")
            font.family: face.font
            font.pixelSize: 12
            color: face.flash || (face.st && face.st.lastError) ? (face.c.error || "#ffb4ab") : (face.c.on_surface_variant || "#c3c6cf")
        }
        Text {
            id: hints
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: !face.hasDex ? "" : face.tab === 0 ? "⇧←→ move · L leader · N name · B box · X share · R sync"
                  : face.tab === 1 ? "Enter bring back · N name" : face.choosing ? "Enter chooses" : "Enter adds"
            font.family: face.font
            font.pixelSize: 11
            color: Qt.alpha(face.c.on_surface_variant || "#c3c6cf", 0.7)
        }
    }
}
