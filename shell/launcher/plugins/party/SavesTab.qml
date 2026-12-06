// The Saves tab: which save is active (real or test), switching between them, resetting one, and below that the
// real save's archives (Restore) or the test save's cheats. ↑/↓ pick a row, Enter runs it. A cheat takes its
// arguments from the bar text ("5000" on the money row, then Enter). Resetting the test save asks for a second Enter;
// resetting the real one asks for the lead's name in the bar. Esc (in Face.qml) cancels either.
// See docs/specs/2026-12-06-party-saves-design.md. Shown without a team too, so an empty test save can switch back.
import QtQuick
import "party.js" as Party
import "cheats.js" as Cheats

Item {
    id: saves
    property var api: null
    property var pv: null
    signal said(string err)
    readonly property var c: api ? api.colors : ({})
    readonly property string font: api ? api.font : ""
    readonly property var st: pv ? pv.state : null
    readonly property bool isTest: !!pv && pv.isTest
    readonly property string other: isTest ? "real" : "test"

    readonly property var rows: {
        const r = [{ kind: "switch", title: "Switch to the " + other + " save", sub: "" }]
        if (st) r.push({ kind: "reset", title: isTest ? "Reset the test save" : "Reset the real save",
                         sub: isTest ? "Starts it empty" : "A copy goes to party-archive/ first" })
        if (!isTest) {
            for (const a of (pv ? pv.archives || [] : []))
                r.push({ kind: "archive", title: "Restore " + a.stamp, sub: "team Lv " + a.level + " · " + a.lead, file: a.file })
        } else if (st) {
            for (const ch of Cheats.LIST) r.push({ kind: "cheat", name: ch.name, title: ch.title, sub: ch.hint })
        }
        return r
    }
    property int cur: 0
    readonly property var row: cur >= 0 && cur < rows.length ? rows[cur] : null
    // "test" while waiting for the second Enter, "real" while waiting for the lead's name in the bar
    property string confirm: ""
    onCurChanged: confirm = ""
    onRowsChanged: if (cur >= rows.length) cur = Math.max(0, rows.length - 1)
    onIsTestChanged: { confirm = ""; cur = 0; if (visible && !isTest && pv) pv.refreshArchives() }
    onVisibleChanged: {
        if (!visible) { confirm = ""; return }
        if (pv && !isTest) pv.refreshArchives()
    }

    readonly property string barHint: confirm === "real" ? "Type " + (pv ? pv.leadName() : "") + " to reset the real save (Esc cancels)"
                                    : row && row.kind === "cheat" ? row.title + ": " + row.sub : ""

    function handleKey(k) {
        if (k === Qt.Key_Up) { cur = Math.max(0, cur - 1); list.positionViewAtIndex(cur, ListView.Contain); return true }
        if (k === Qt.Key_Down) { cur = Math.min(rows.length - 1, cur + 1); list.positionViewAtIndex(cur, ListView.Contain); return true }
        if (k === Qt.Key_Return || k === Qt.Key_Enter) { enter(); return true }
        return false
    }
    function enter() {
        if (!row || !pv) return
        if (row.kind === "switch") { said(pv.setSlot(other)); return }
        if (row.kind === "reset") {
            if (isTest) {
                if (confirm !== "test") { confirm = "test"; return }
                confirm = ""
                said(pv.resetTest() || "Test save reset")
            } else confirm = "real"                        // the bar now asks for the lead's name
            return
        }
        if (row.kind === "archive") { said(pv.restoreArchive(row.file) || "Restored"); return }
        if (row.kind === "cheat") submit("")
    }
    // The bar's text on Enter. True when it was used (the bar clears).
    function submit(text) {
        if (!pv) return false
        if (confirm === "real") {
            confirm = ""
            said(pv.resetReal(text))
            return true
        }
        if (!row || row.kind !== "cheat") return false
        const p = Cheats.parse(row.name, text, pv.state, pv.dex, pv.moves)
        if (p.error) { said(p.error); return false }
        const err = pv.act("cheat:" + row.name, p.a, p.b)
        said(err || row.title + ": done")
        return !err
    }

    // ---- top: the active save ----
    Column {
        id: top
        width: parent.width
        spacing: 6
        Row {
            spacing: 10
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: saves.isTest ? "Test save" : "Real save"
                font.family: saves.font
                font.pixelSize: 20
                font.weight: Font.DemiBold
                color: saves.c.on_surface || "#e2e2e9"
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: saves.isTest
                text: "TEST"
                font.family: saves.font
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: saves.c.tertiary || "#d8bde3"
            }
        }
        Text {
            visible: !!saves.st
            text: saves.st ? Party.rank(Party.teamLevel(saves.st)) + " · team Lv " + Party.teamLevel(saves.st)
                             + " · last played " + saves.pv.ago(saves.st.lastTick) : ""
            font.family: saves.font
            font.pixelSize: 13
            color: saves.c.on_surface_variant || "#c3c6cf"
        }
        Text {
            width: parent.width
            elide: Text.ElideRight
            text: saves.st ? saves.st.team.map(m => saves.pv.name(m)).join(" · ") : "Empty — choose a first Pokémon on the Dex tab"
            font.family: saves.font
            font.pixelSize: 13
            color: saves.st ? (saves.c.on_surface || "#e2e2e9") : (saves.c.on_surface_variant || "#c3c6cf")
        }
    }
    Rectangle {
        id: rule
        y: top.height + 12
        width: parent.width; height: 1
        color: Qt.alpha(saves.c.outline || "#8d9199", 0.25)
    }

    // ---- rows ----
    ListView {
        id: list
        y: rule.y + 12
        width: parent.width
        height: parent.height - y
        clip: true
        model: saves.rows
        currentIndex: saves.cur
        highlightMoveDuration: 0
        boundsBehavior: Flickable.StopAtBounds
        delegate: Rectangle {
            id: r
            required property var modelData
            required property int index
            readonly property bool on: saves.cur === index
            readonly property bool asking: on && modelData.kind === "reset" && saves.confirm !== ""
            width: ListView.view.width - 8
            height: 34
            radius: 10
            color: asking ? Qt.alpha(saves.c.error || "#ffb4ab", 0.16)
                   : on ? Qt.alpha(saves.c.primary || "#aec9eb", 0.18) : "transparent"
            Text {
                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                text: r.asking && saves.confirm === "test" ? "Press Enter again to reset the test save"
                      : r.asking ? "Type " + (saves.pv ? saves.pv.leadName() : "") + " in the bar, then Enter"
                      : r.modelData.title
                font.family: saves.font
                font.pixelSize: 13
                font.weight: r.on ? Font.DemiBold : Font.Normal
                color: r.asking || r.modelData.kind === "reset" ? (saves.c.error || "#ffb4ab")
                       : r.modelData.kind === "cheat" ? (saves.c.tertiary || "#d8bde3") : (saves.c.on_surface || "#e2e2e9")
            }
            Text {
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                visible: !r.asking
                text: r.modelData.sub || ""
                font.family: saves.font
                font.pixelSize: 12
                color: saves.c.on_surface_variant || "#c3c6cf"
            }
            MouseArea {
                anchors.fill: parent
                onClicked: saves.cur = r.index
                onDoubleClicked: { saves.cur = r.index; saves.enter() }
            }
        }
    }
}
