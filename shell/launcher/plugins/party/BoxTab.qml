// The Box tab, like a PC box in the games (our own art): the selected Pokémon's details on the left; on the right a
// name plate ("◀ Box 3 ▶", "12 / 30") over a framed wallpaper panel where 30 sprites stand in a 6 × 5 grid, and the
// team as a strip of 6 slots below. A bobbing hand points at the cursor slot and carries a Pokémon while moving it
// (Enter, or a mouse drag). BoxTab never changes the save: it emits moveRequested / summaryRequested /
// wallRequested and Face calls the Provider (and shows errors). Face sends keys through handleKey first.
import QtQuick
import "../../core"
import "party.js" as Party
import "dex.js" as Dex
import "box.js" as Box
import "stats.js" as Stats

FocusScope {
    id: tab
    property var api: null
    property var state: null                  // the save
    property var dex: ({})
    property string cache: ""
    property var c: ({})
    property string font: ""
    property int box: 0                       // the box shown, 0-based
    property string area: "box"               // "box" or "team"
    property int slot: 0                      // box slot 0–29, or team index 0–5
    property int carrying: 0                  // uid lifted by Enter or a drag, 0 none
    readonly property var current: !state ? null
        : area === "team" ? (slot < state.team.length ? state.team[slot] : null)
        : state.boxes && state.boxes[box] ? state.boxes[box][slot] || null : null
    signal moveRequested(int uid, var target)
    signal summaryRequested(int uid)
    signal wallRequested(int box, int wall)

    readonly property int wall: state ? Box.wall(state, box) : box % Box.WALLS
    readonly property var carried: carrying && state ? Box.at(state, Box.find(state, carrying)) : null
    readonly property var shown: carried || current           // what the left panel describes
    readonly property int filled: state && state.boxes && state.boxes[box] ? state.boxes[box].filter(m => !!m).length : 0

    // ---- moving the cursor and flipping boxes ----
    property int flipDir: 1
    function flip(d) {
        box = (box + d + Box.BOXES) % Box.BOXES
        flipDir = d
        slide.restart()
    }
    function select(a, i) { area = a; slot = i; tab.forceActiveFocus() }
    function targetAt(a, i) { return a === "team" ? { where: "team", index: i } : { where: "box", box: box, slot: i } }
    function samePlace(uid, t) {
        const f = state ? Box.find(state, uid) : null
        if (!f || f.where !== t.where) return false
        return f.where === "team" ? f.index === t.index : f.box === t.box && f.slot === t.slot
    }
    function drop(uid, t) { if (t && !samePlace(uid, t)) moveRequested(uid, t) }

    function handleKey(e) {
        const k = e.key
        const mods = e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier | Qt.ShiftModifier)
        if (mods === Qt.ControlModifier && (k === Qt.Key_Left || k === Qt.Key_Right)) { flip(k === Qt.Key_Left ? -1 : 1); return true }
        if (mods) return false
        const col = slot % Box.COLS, row = Math.floor(slot / Box.COLS)
        if (k === Qt.Key_Left) {
            if (area === "team") slot = Math.max(0, slot - 1)
            else if (col === 0) { flip(-1); slot += Box.COLS - 1 }
            else slot--
            return true
        }
        if (k === Qt.Key_Right) {
            if (area === "team") slot = Math.min(5, slot + 1)
            else if (col === Box.COLS - 1) { flip(1); slot -= Box.COLS - 1 }
            else slot++
            return true
        }
        if (k === Qt.Key_Up) {
            if (area === "team") { area = "box"; slot = (Box.ROWS - 1) * Box.COLS + Math.min(slot, Box.COLS - 1) }
            else if (row > 0) slot -= Box.COLS
            return true
        }
        if (k === Qt.Key_Down) {
            if (area === "box" && row === Box.ROWS - 1) { area = "team"; slot = Math.min(5, col) }
            else if (area === "box") slot += Box.COLS
            return true
        }
        if (k === Qt.Key_Return || k === Qt.Key_Enter) {
            if (carrying) { const uid = carrying; carrying = 0; drop(uid, targetAt(area, slot)); return true }
            if (current) { carrying = current.uid; return true }
            return false
        }
        if (k === Qt.Key_Escape && carrying) { carrying = 0; return true }
        if (k === Qt.Key_W) { wallRequested(box, (wall + 1) % Box.WALLS); return true }
        if (k === Qt.Key_S && current) { summaryRequested(current.uid); return true }
        return false
    }

    // ---- mouse drag and drop (BoxSlot calls these with points in BoxTab's coordinates) ----
    property bool dragging: false
    property point dragPt: Qt.point(0, 0)
    property int hoverDir: 0                  // -1 / 1 while a drag hovers ◀ / ▶
    function over(item, p) { const q = item.mapFromItem(tab, p.x, p.y); return item.contains(q) }
    function slotAt(p) {
        let q = panel.mapFromItem(tab, p.x, p.y)
        if (q.x >= 0 && q.y >= 0 && q.x < panel.width && q.y < panel.height) {
            const col = Math.min(Box.COLS - 1, Math.floor(q.x / (panel.width / Box.COLS)))
            const row = Math.min(Box.ROWS - 1, Math.floor(q.y / (panel.height / Box.ROWS)))
            return { area: "box", slot: row * Box.COLS + col }
        }
        q = strip.mapFromItem(tab, p.x, p.y)
        if (q.x >= 0 && q.y >= 0 && q.x < strip.width && q.y < strip.height)
            return { area: "team", slot: Math.max(0, Math.min(5, Math.floor((q.x - teamRow.x) / (teamRow.width / 6)))) }
        return null
    }
    function dragStart(uid, a, i, p) { area = a; slot = i; carrying = uid; dragging = true; dragPt = p; tab.forceActiveFocus() }
    function dragMove(p) {
        dragPt = p
        hoverDir = over(arrowL, p) ? -1 : over(arrowR, p) ? 1 : 0
        const s = slotAt(p)
        if (s) { area = s.area; slot = s.slot }
    }
    function dragEnd(p) {
        const s = slotAt(p), uid = carrying
        dragging = false; hoverDir = 0; carrying = 0
        if (s) drop(uid, targetAt(s.area, s.slot))
    }
    function dragCancel() { dragging = false; hoverDir = 0; carrying = 0 }
    Timer { interval: 500; repeat: true; running: tab.dragging && tab.hoverDir !== 0; onTriggered: tab.flip(tab.hoverDir) }

    // ---- left: the details of the Pokémon under the cursor (or the one being moved) ----
    Item {
        id: left
        width: 190
        anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
        readonly property var m: tab.shown
        readonly property var info: m && tab.dex[m.species] ? tab.dex[m.species] : null
        readonly property var fx: m ? Stats.natureEffect(m.nature) : null
        Rectangle {
            anchors.fill: parent
            radius: 16
            color: Qt.alpha(tab.c.surface_container || "#1d2024", 0.7)
        }
        Column {
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12; topMargin: 14 }
            spacing: 5
            visible: !!left.m
            PokeSprite {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 96; height: 96
                cache: tab.cache
                species: left.m ? left.m.species : 0
                shiny: !!(left.m && left.m.shiny)
                glyphColor: tab.c.on_surface_variant || "#888888"
                glyphFont: tab.api ? tab.api.monoFont : glyphFont
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: !left.m ? "" : (left.m.shiny ? "✨ " : "") + Party.displayName(left.m, tab.dex)
                font.family: tab.font; font.pixelSize: 15; font.weight: Font.DemiBold
                color: tab.c.on_surface || "#e2e2e9"
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: left.m ? "#" + String(left.m.species).padStart(3, "0") + " · " + Dex.name(tab.dex, left.m.species) : ""
                font.family: tab.font; font.pixelSize: 11
                color: tab.c.on_surface_variant || "#c3c6cf"
            }
            TypePills {
                anchors.horizontalCenter: parent.horizontalCenter
                types: left.info ? left.info.types : []
                font: tab.font
                size: 10
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 6
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: left.m ? "Lv " + left.m.level : ""
                    font.family: tab.font; font.pixelSize: 12; font.weight: Font.DemiBold
                    color: tab.c.on_surface || "#e2e2e9"
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 90; height: 5; radius: 2.5
                    color: Qt.alpha(tab.c.outline || "#8d9199", 0.35)
                    Rectangle {
                        readonly property real p: !left.m || left.m.level >= 100 ? 1 : left.m.xp / Party.levelCost(left.m.level)
                        width: parent.width * Math.max(0, Math.min(1, p)); height: parent.height; radius: 2.5
                        color: tab.c.primary || "#aec9eb"
                    }
                }
            }
            HpBar {
                anchors.horizontalCenter: parent.horizontalCenter
                share: shareOf(left.m)
                status: left.m && left.m.status ? left.m.status : ""
                fainted: !!(left.m && left.m.fainted)
                barWidth: 90
                barHeight: 5
                font: tab.font
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: !left.m ? "" : left.m.nature + (left.fx && left.fx.up ? " · +" + Stats.SHORT[left.fx.up] + " −" + Stats.SHORT[left.fx.down] : "")
                font.family: tab.font; font.pixelSize: 11
                color: tab.c.on_surface_variant || "#c3c6cf"
            }
        }
        Text {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12 }
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: tab.carried ? "Moving " + Party.displayName(tab.carried, tab.dex) + " · Enter to place · Esc cancel"
                  : left.m ? "S summary · W wallpaper" : "W wallpaper"
            font.family: tab.font; font.pixelSize: 11
            font.weight: tab.carried ? Font.DemiBold : Font.Normal
            color: tab.carried ? (tab.c.primary || "#aec9eb") : Qt.alpha(tab.c.on_surface_variant || "#c3c6cf", 0.75)
        }
    }

    // ---- right: name plate, the box panel, the team strip ----
    Item {
        id: right
        anchors { top: parent.top; bottom: parent.bottom; left: left.right; right: parent.right; leftMargin: 14 }

        Rectangle {
            id: plate
            anchors { top: parent.top; horizontalCenter: parent.horizontalCenter }
            width: 250; height: 30
            radius: 12; bottomLeftRadius: 4; bottomRightRadius: 4
            color: paper.main
            border.width: 1.5
            border.color: Qt.darker(paper.main, 1.35)
            Press { hoverScale: 1.02; onClicked: tab.wallRequested(tab.box, (tab.wall + 1) % Box.WALLS) }
            Text {
                anchors.centerIn: parent
                text: "Box " + (tab.box + 1)
                font.family: tab.font; font.pixelSize: 14; font.weight: Font.Bold
                color: paper.onMain
            }
            Repeater {
                model: 2
                Item {
                    id: arrow
                    required property int index
                    readonly property int dir: index === 0 ? -1 : 1
                    width: 34; height: plate.height
                    x: index === 0 ? 2 : plate.width - width - 2
                    Component.onCompleted: if (index === 0) tab.arrowL = arrow; else tab.arrowR = arrow
                    Text {
                        anchors.centerIn: parent
                        text: arrow.dir < 0 ? "◀" : "▶"
                        font.pixelSize: 13
                        color: paper.onMain
                        opacity: tab.dragging && tab.hoverDir === arrow.dir ? 1 : 0.8
                        scale: tab.dragging && tab.hoverDir === arrow.dir ? 1.3 : 1
                        Behavior on scale { NumberAnimation { duration: 120 } }
                    }
                    Press { onClicked: tab.flip(arrow.dir) }
                }
            }
        }
        Text {
            anchors { right: parent.right; verticalCenter: plate.verticalCenter; rightMargin: 4 }
            text: tab.filled + " / " + Box.SLOTS
            font.family: tab.font; font.pixelSize: 11
            color: tab.c.on_surface_variant || "#c3c6cf"
        }

        // the box: a frame in the wallpaper's colour, the wallpaper inside with rounded corners
        Rectangle {
            id: frame
            anchors { top: plate.bottom; left: parent.left; right: parent.right; bottom: strip.top; topMargin: 4; bottomMargin: 8 }
            radius: 16
            color: Qt.darker(paper.main, 1.25)
            Item {
                id: panel
                anchors { fill: parent; margins: 5 }
                clip: true                     // the slide stays inside the frame
                Item {
                    anchors.fill: parent
                    Item {
                        id: slider
                        width: parent.width; height: parent.height
                        Wallpaper { id: paper; theme: tab.wall; c: tab.c; radius: 12 }
                        Repeater {
                            model: Box.SLOTS
                            BoxSlot {
                                owner: tab
                                area: "box"
                                x: (index % Box.COLS) * panel.width / Box.COLS
                                y: Math.floor(index / Box.COLS) * panel.height / Box.ROWS
                                width: panel.width / Box.COLS
                                height: panel.height / Box.ROWS
                                member: tab.state && tab.state.boxes && tab.state.boxes[tab.box] ? tab.state.boxes[tab.box][index] || null : null
                            }
                        }
                    }
                }
                Rectangle {                    // a thin inner rim, like the games' box edge
                    anchors.fill: parent
                    radius: 12
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.alpha("#000000", 0.25)
                }
            }
        }
        ParallelAnimation {
            id: slide
            NumberAnimation { target: slider; property: "x"; from: tab.flipDir * 40; to: 0; duration: 150; easing.type: Easing.OutCubic }
            NumberAnimation { target: slider; property: "opacity"; from: 0; to: 1; duration: 150 }
        }

        // the team, the games' party column turned sideways
        Rectangle {
            id: strip
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 70
            radius: 16
            color: Qt.alpha(tab.c.surface_container_lowest || "#0c0e12", 0.85)
            border.width: 1
            border.color: Qt.alpha(tab.c.outline_variant || "#43474e", 0.6)
            Row {
                id: teamRow
                anchors { fill: parent; margins: 4 }
                Repeater {
                    model: 6
                    BoxSlot {
                        owner: tab
                        area: "team"
                        width: teamRow.width / 6
                        height: teamRow.height
                        member: tab.state && index < tab.state.team.length ? tab.state.team[index] : null
                    }
                }
            }
        }
    }
    property Item arrowL: null
    property Item arrowR: null

    // ---- the hand, and the Pokémon it carries ----
    // the cursor slot's rect in BoxTab coordinates
    readonly property rect cursorRect: {
        if (area === "team") {
            const w = teamRow.width / 6
            return Qt.rect(right.x + strip.x + teamRow.x + slot * w, right.y + strip.y + teamRow.y, w, teamRow.height)
        }
        const cw = panel.width / Box.COLS, ch = panel.height / Box.ROWS
        return Qt.rect(right.x + frame.x + panel.x + (slot % Box.COLS) * cw,
                       right.y + frame.y + panel.y + Math.floor(slot / Box.COLS) * ch, cw, ch)
    }
    readonly property point carryAt: dragging ? dragPt : Qt.point(cursorRect.x + cursorRect.width / 2, cursorRect.y + cursorRect.height / 2 - 12)

    Item {
        id: carry
        visible: !!tab.carried
        width: 48; height: 48
        x: tab.carryAt.x - width / 2
        y: tab.carryAt.y - height / 2
        Behavior on x { enabled: !tab.dragging; NumberAnimation { duration: 90 } }
        Behavior on y { enabled: !tab.dragging; NumberAnimation { duration: 90 } }
        Rectangle {                            // the shadow it casts while lifted
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: -6 }
            anchors.horizontalCenterOffset: 3
            width: 30; height: 8; radius: 4
            color: "#000000"
            opacity: 0.22
        }
        PokeSprite {
            anchors.fill: parent
            scale: 1.1
            cache: tab.cache
            species: tab.carried ? tab.carried.species : 0
            shiny: !!(tab.carried && tab.carried.shiny)
            glyphColor: tab.c.on_surface_variant || "#888888"
            glyphFont: tab.api ? tab.api.monoFont : glyphFont
        }
    }
    HandCursor {
        id: hand
        c: tab.c
        visible: !!tab.state
        holding: !!tab.carried
        x: (tab.carried ? tab.carryAt.x : tab.cursorRect.x + tab.cursorRect.width / 2) - tipX
        y: tab.carried ? carry.y - height + 10 : tab.cursorRect.y - 10
        Behavior on x { enabled: !tab.dragging; NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
        Behavior on y { enabled: !tab.dragging; NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
    }
}
