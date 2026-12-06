// The match view: a stored fight (fights.js entry) played back over the face, like the summary (the face grows to
// 860 × 580). Both active Pokémon on platforms (yours left, the sprite mirrored to face right), HP bars that slide,
// status chips, the benches as icons that grey out when fainted, and the engine's lines as commentary. Each line is
// one step; a step carries the snapshot `s` = [a active, a HPs, a statuses, b active, b HPs, b statuses], so the
// picture is always the engine's. Keys (Face calls handleKey): Space pause, 1 / 2 / 4 speed (1× = 1.2 s a line),
// S skip to the end, Esc closes (the result already stands). The end card shows the result and who fought.
// See docs/specs/2026-12-06-party-battles-design.md, "UI".
import QtQuick
import "dex.js" as Dex
import "routes.js" as Routes

FocusScope {
    id: match
    anchors.fill: parent
    property var api: null
    property var pv: null
    property var fight: null
    property int step: -1                        // the last line shown; -1 before the first
    property bool paused: false
    property int speed: 1
    signal closed()
    readonly property var c: api ? api.colors : ({})
    readonly property string font: api ? api.font : ""
    readonly property var dex: pv ? pv.dex : ({})
    readonly property var turns: fight && fight.turns ? fight.turns : []
    readonly property bool done: !!fight && step >= turns.length - 1
    readonly property var snap: step >= 0 && step < turns.length ? turns[step].s : null
    readonly property var line: step >= 0 && step < turns.length ? turns[step] : null
    readonly property bool won: !!fight && fight.winner === "a"

    function open(f) { fight = f; step = -1; paused = false; speed = 1; visible = true; forceActiveFocus() }
    function start(side) { return fight && fight[side] ? fight[side] : [] }
    // the side's active index, HP and status of fighter i at the current step (the start before the first line)
    function active(side) { return !snap ? -1 : side === "a" ? snap[0] : snap[3] }
    function hp(side, i) {
        const f = start(side)[i]
        if (!f) return 0
        return !snap ? f.hp : (side === "a" ? snap[1] : snap[4])[i]
    }
    function status(side, i) {
        const f = start(side)[i]
        if (!f) return ""
        return !snap ? (f.status || "") : (side === "a" ? snap[2] : snap[5])[i] || ""
    }
    function title() {
        if (!fight) return ""
        const r = Routes.route(fight.route)
        return fight.kind === "gym" ? (r ? r.name + " Gym" : "Gym") : "Wild battle" + (r ? " · " + r.name : "")
    }
    function endText() {
        if (!fight) return ""
        if (fight.kind === "gym") return won ? "You won the badge!" : "Lost: the gym is closed for an hour"
        return won ? "You won!" : "The wild Pokémon won"
    }

    function handleKey(e) {
        const k = e.key
        if (k === Qt.Key_Escape) { visible = false; closed(); return true }
        if (k === Qt.Key_Space) { paused = !paused; return true }
        if (k === Qt.Key_1) { speed = 1; return true }
        if (k === Qt.Key_2) { speed = 2; return true }
        if (k === Qt.Key_4) { speed = 4; return true }
        if (k === Qt.Key_S) { step = turns.length - 1; return true }
        return true                                     // nothing reaches the face below
    }
    Keys.onPressed: event => { event.accepted = handleKey(event) }

    Timer {
        interval: 1200 / match.speed
        repeat: true
        running: match.visible && !match.paused && !match.done
        triggeredOnStart: match.step < 0
        onTriggered: match.step++
    }
    onStepChanged: {
        feed.positionViewAtEnd()
        const l = line
        if (!l) return
        if (l.dmg > 0) (l.side === "a" ? foeSpot : mySpot).hit()
    }

    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true }

    // ---- header ----
    Text {
        id: head
        anchors { left: parent.left; top: parent.top; leftMargin: 20; topMargin: 14 }
        text: match.title() + (match.line && match.line.t ? "   ·   Turn " + match.line.t : "")
        font.family: match.font
        font.pixelSize: 13
        font.weight: Font.DemiBold
        color: match.c.on_surface_variant || "#c3c6cf"
    }
    Text {
        anchors { right: parent.right; rightMargin: 20; verticalCenter: head.verticalCenter }
        text: (match.paused ? "Paused · " : "") + match.speed + "×   Space pause · 1 2 4 speed · S skip · Esc close"
        font.family: match.font
        font.pixelSize: 11
        color: Qt.alpha(match.c.on_surface_variant || "#c3c6cf", 0.8)
    }

    // ---- the field: one spot per side ----
    component Spot: Item {
        id: spot
        property string side: "a"
        readonly property int i: match.active(side)
        readonly property var f: i >= 0 ? match.start(side)[i] : null
        readonly property int now: f ? match.hp(side, i) : 0
        property real dx: 0
        function hit() { shake.restart() }
        width: 300; height: 230
        SequentialAnimation {
            id: shake
            NumberAnimation { target: spot; property: "dx"; to: 8; duration: 60 }
            NumberAnimation { target: spot; property: "dx"; to: -8; duration: 80 }
            NumberAnimation { target: spot; property: "dx"; to: 0; duration: 60 }
        }
        Rectangle {   // the platform
            id: platform
            width: 200; height: 28; radius: 14
            anchors { horizontalCenter: parent.horizontalCenter; bottom: plate.top; bottomMargin: 14 }
            color: Qt.alpha(spot.f && spot.f.types ? Dex.typeColor(spot.f.types[0]) : "#8d9199", 0.25)
        }
        PokeSprite {
            width: 110; height: 110
            anchors { horizontalCenter: platform.horizontalCenter; bottom: platform.verticalCenter; bottomMargin: -6 }
            visible: !!spot.f
            opacity: spot.now > 0 ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 500 } }
            cache: match.pv ? match.pv.cache : ""
            species: spot.f ? spot.f.species : 0
            shiny: !!(spot.f && spot.f.shiny)
            playing: match.visible
            transform: [
                Scale { origin.x: 55; xScale: spot.side === "a" ? -1 : 1 },     // the sprites face left: ours turns round
                Translate { x: spot.dx }
            ]
        }
        Rectangle {
            id: plate
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 58
            radius: 14
            color: Qt.alpha(match.c.surface_container_high || "#272a2f", 0.9)
            visible: !!spot.f
            Column {
                anchors { fill: parent; leftMargin: 12; rightMargin: 12; topMargin: 8 }
                spacing: 6
                Item {
                    width: parent.width; height: nm.implicitHeight
                    Text {
                        id: nm
                        text: spot.f ? spot.f.name : ""
                        font.family: match.font
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        color: match.c.on_surface || "#e2e2e9"
                    }
                    Text {
                        anchors.right: parent.right
                        text: spot.f ? "Lv " + spot.f.level + "   " + spot.now + " / " + spot.f.maxHp : ""
                        font.family: match.font
                        font.pixelSize: 12
                        color: match.c.on_surface_variant || "#c3c6cf"
                    }
                }
                HpBar {
                    share: spot.f && spot.f.maxHp ? spot.now / spot.f.maxHp : 0
                    status: spot.f ? match.status(spot.side, spot.i) : ""
                    fainted: !!spot.f && spot.now <= 0
                    barWidth: 200
                    barHeight: 6
                    font: match.font
                }
            }
        }
        Row {   // the bench: every fighter of this side, greyed when down
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top }
            spacing: 2
            Repeater {
                model: match.start(spot.side)
                PokeSprite {
                    required property var modelData
                    required property int index
                    width: 30; height: 30
                    cache: match.pv ? match.pv.cache : ""
                    species: modelData.species
                    shiny: !!modelData.shiny
                    playing: false
                    opacity: match.hp(spot.side, index) > 0 ? (index === spot.i ? 1 : 0.7) : 0.2
                }
            }
        }
    }
    Spot { id: mySpot; side: "a"; anchors { left: parent.left; leftMargin: 30; top: head.bottom; topMargin: 16 } }
    Spot { id: foeSpot; side: "b"; anchors { right: parent.right; rightMargin: 30; top: head.bottom; topMargin: 16 } }

    // ---- commentary ----
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; top: mySpot.bottom; margins: 20; topMargin: 16 }
        radius: 12
        color: Qt.alpha(match.c.surface_container || "#1d2024", 0.8)
        ListView {
            id: feed
            anchors { fill: parent; margins: 10 }
            clip: true
            model: match.turns.slice(0, match.step + 1)
            boundsBehavior: Flickable.StopAtBounds
            delegate: Text {
                required property var modelData
                required property int index
                width: feed.width
                wrapMode: Text.Wrap
                text: modelData.text
                font.family: match.font
                font.pixelSize: 13
                font.weight: index === match.step ? Font.DemiBold : Font.Normal
                color: modelData.kind === "faint" ? (match.c.error || "#ffb4ab")
                       : modelData.side === "a" ? (match.c.on_surface || "#e2e2e9") : (match.c.on_surface_variant || "#c3c6cf")
            }
        }
    }

    // ---- the end card ----
    Rectangle {
        visible: match.done
        anchors.centerIn: parent
        width: 360
        height: endCol.implicitHeight + 32
        radius: 16
        color: Qt.alpha(match.c.surface || "#111318", 0.95)
        border.width: 1
        border.color: Qt.alpha(match.won ? (match.c.tertiary || "#d8bde3") : (match.c.error || "#ffb4ab"), 0.7)
        Column {
            id: endCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
            spacing: 8
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: match.endText()
                font.family: match.font
                font.pixelSize: 18
                font.weight: Font.Bold
                color: match.won ? (match.c.tertiary || "#d8bde3") : (match.c.error || "#ffb4ab")
            }
            Repeater {
                model: match.start("a")
                Row {
                    required property var modelData
                    required property int index
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8
                    Text {
                        width: 150
                        elide: Text.ElideRight
                        text: modelData.name + " · Lv " + modelData.level
                        font.family: match.font
                        font.pixelSize: 12
                        color: match.c.on_surface || "#e2e2e9"
                    }
                    HpBar {
                        share: modelData.maxHp ? match.hp("a", index) / modelData.maxHp : 0
                        status: match.status("a", index)
                        fainted: match.hp("a", index) <= 0
                        barWidth: 100
                        font: match.font
                    }
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Esc closes"
                font.family: match.font
                font.pixelSize: 11
                color: match.c.on_surface_variant || "#c3c6cf"
            }
        }
    }
}
