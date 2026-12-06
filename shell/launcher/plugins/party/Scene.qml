// The `:` bar's little scene: our pixel trainer walks right with the party leader behind, over the current route's
// ground, under a sky that follows the clock. Everything scrolls at the day's pace (1x, up to 2x with 10+
// contributions today). One Canvas clipped to a rounded rect; it only animates while Spotlight is on screen.
import QtQuick
import "trainer.js" as T
import "routes.js" as Routes

Item {
    id: scene
    clip: true                           // a wild one running off leaves the box
    property string route: "meadow"
    property real pace: 1
    property string cache: ""
    property int leader: 0              // species, 0 = none yet
    property bool shiny: false
    property color edge: "#40ffffff"
    property var event: null             // the Provider's lastEvent: a wild Pokémon pops up next to the trainer
    property var battle: null            // the Provider's lastBattle: replayed once, round by round
    property bool resting: false         // everyone in the lineup fainted: the trainer waits until someone is back

    readonly property var look: T.theme(route)
    readonly property bool live: visible && (!Window.window || Window.window.visible)
    property real t: 0                   // scene seconds (already scaled by pace)
    property real hour: new Date().getHours() + new Date().getMinutes() / 60
    readonly property int px: 2         // one trainer pixel on screen
    readonly property int groundH: 12
    readonly property int frame: Math.floor(t * 6) % 4

    Timer {
        interval: 33; repeat: true; running: scene.live
        property double last: 0
        onRunningChanged: last = 0
        onTriggered: {
            const now = Date.now()
            if (last && !scene.replaying && !scene.resting)                                        // they stop to fight and to rest
                scene.t += Math.min(0.1, (now - last) / 1000) * scene.pace
            last = now
            canvas.requestPaint()
        }
    }
    Timer {
        interval: 60000; repeat: true; running: scene.live; triggeredOnStart: true
        onTriggered: { const d = new Date(); scene.hour = d.getHours() + d.getMinutes() / 60 }
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        onPaint: {
            const ctx = getContext("2d")
            const w = width, h = height, t = scene.t, look = scene.look
            const gy = h - scene.groundH
            ctx.reset()
            ctx.save()
            ctx.beginPath()
            ctx.roundedRect(0.5, 0.5, w - 1, h - 1, 10, 10)
            ctx.clip()

            // sky
            const sky = look.sky || T.skyColors(scene.hour)
            const g = ctx.createLinearGradient(0, 0, 0, gy)
            g.addColorStop(0, sky[0]); g.addColorStop(1, sky[1])
            ctx.fillStyle = g
            ctx.fillRect(0, 0, w, gy)

            // stars at night, clouds by day (indoors: neither)
            if (!look.sky && T.isNight(scene.hour)) {
                ctx.fillStyle = "#e8ecff"
                for (let i = 0; i < 18; i++) {
                    const x = ((i * 53.7 - t * 1.5) % (w + 20) + w + 20) % (w + 20) - 10
                    const y = (i * 37) % Math.max(1, gy - 22) + 3
                    ctx.globalAlpha = 0.4 + 0.6 * Math.abs(Math.sin(t * 0.7 + i))
                    ctx.fillRect(Math.round(x), y, i % 4 ? 1 : 2, i % 4 ? 1 : 2)
                }
                ctx.globalAlpha = 1
            } else if (!look.sky) {
                ctx.fillStyle = "rgba(255,255,255,0.85)"
                for (let i = 0; i < 4; i++) {
                    const span = w + 60
                    const x = ((i * 83 - t * 5) % span + span) % span - 40
                    const y = 6 + (i * 11) % 18
                    cloud(ctx, Math.round(x), y)
                }
            }

            // the middle layer
            mid(ctx, look.midKind, look.mid, w, gy, t * 12)

            // ground and grass tufts
            ctx.fillStyle = look.ground
            ctx.fillRect(0, gy, w, scene.groundH)
            ctx.fillStyle = look.grass
            const off = (t * 40) % 14
            for (let x = -off; x < w + 14; x += 14) {
                ctx.fillRect(Math.round(x), gy, 2, 2)
                ctx.fillRect(Math.round(x) + 2, gy - 2, 2, 4)
                ctx.fillRect(Math.round(x) + 4, gy, 2, 2)
                ctx.fillRect(Math.round(x) + 7, gy + 6, 2, 2)
            }
            ctx.fillStyle = "rgba(0,0,0,0.12)"
            ctx.fillRect(0, gy + scene.groundH - 3, w, 3)
            if (!look.sky && T.isNight(scene.hour)) {          // moonlight over the land, not the trainer
                ctx.fillStyle = "rgba(10,18,60,0.38)"
                ctx.fillRect(0, gy - 60, w, 60 + scene.groundH)
            }

            // the trainer
            const f = T.FRAMES[scene.frame], s = scene.px
            const tx = trainerX(), ty = gy + 3 - T.H * s + T.BOB[scene.frame] * s
            ctx.fillStyle = "rgba(0,0,0,0.18)"
            ctx.fillRect(tx + 6, gy + 2, T.W * s - 10, 3)
            for (let r = 0; r < T.H; r++) {
                const row = f[r]
                for (let c = 0; c < T.W; c++) {
                    const ch = row[c]
                    if (ch === ".") continue
                    ctx.fillStyle = T.PALETTE[ch]
                    ctx.fillRect(tx + c * s, ty + r * s, s, s)
                }
            }
            ctx.restore()

            // a thin edge
            ctx.strokeStyle = scene.edge
            ctx.lineWidth = 1
            ctx.beginPath()
            ctx.roundedRect(0.5, 0.5, w - 1, h - 1, 10, 10)
            ctx.stroke()
        }

        function cloud(ctx, x, y) {
            ctx.fillRect(x + 4, y, 12, 2)
            ctx.fillRect(x, y + 2, 24, 4)
            ctx.fillRect(x + 6, y + 6, 14, 2)
        }

        // Repeating shapes, `off` px scrolled. Each kind has its own period.
        function mid(ctx, kind, col, w, gy, off) {
            ctx.fillStyle = col
            const tile = (period, draw) => {
                const o = off % period
                for (let x = -o - period; x < w + period; x += period) draw(Math.round(x))
            }
            if (kind === "hills") tile(90, x => {
                ctx.beginPath(); ctx.moveTo(x, gy)
                ctx.quadraticCurveTo(x + 25, gy - 26, x + 50, gy); ctx.quadraticCurveTo(x + 70, gy - 14, x + 90, gy)
                ctx.fill()
            })
            else if (kind === "trees") tile(26, x => {
                ctx.beginPath(); ctx.moveTo(x, gy - 4); ctx.lineTo(x + 9, gy - 30 + (x & 7)); ctx.lineTo(x + 18, gy - 4); ctx.fill()
                ctx.fillRect(x + 7, gy - 5, 4, 5)
            })
            else if (kind === "rocks") tile(46, x => {
                ctx.fillRect(x, gy - 10, 16, 10); ctx.fillRect(x + 3, gy - 15, 9, 5); ctx.fillRect(x + 24, gy - 6, 10, 6)
                ctx.fillRect(x + 10, 0, 6, 8); ctx.fillRect(x + 12, 8, 3, 5)                   // stalactite
            })
            else if (kind === "water") {
                ctx.fillRect(0, gy - 14, w, 14)
                ctx.fillStyle = "rgba(255,255,255,0.45)"
                tile(22, x => { ctx.fillRect(x, gy - 10, 8, 1); ctx.fillRect(x + 11, gy - 5, 6, 1) })
            }
            else if (kind === "pylons") tile(110, x => {
                ctx.fillRect(x + 20, gy - 40, 3, 40); ctx.fillRect(x + 12, gy - 36, 19, 2); ctx.fillRect(x + 14, gy - 28, 15, 2)
                ctx.fillStyle = "rgba(20,20,20,0.5)"
                ctx.fillRect(x + 31, gy - 35, 79, 1)
                ctx.fillStyle = col
            })
            else if (kind === "volcano") tile(160, x => {
                ctx.beginPath(); ctx.moveTo(x, gy); ctx.lineTo(x + 55, gy - 34); ctx.lineTo(x + 75, gy - 34); ctx.lineTo(x + 130, gy); ctx.fill()
                ctx.fillStyle = "#f07a2a"; ctx.fillRect(x + 58, gy - 36, 14, 3); ctx.fillStyle = col
            })
            else if (kind === "tower") tile(120, x => {
                ctx.fillRect(x + 30, gy - 44, 26, 44); ctx.fillRect(x + 38, gy - 52, 10, 8)
                ctx.fillStyle = "#e6d27a"
                for (let i = 0; i < 4; i++) ctx.fillRect(x + 36 + (i % 2) * 10, gy - 38 + i * 9, 3, 4)
                ctx.fillStyle = col
            })
            else if (kind === "peaks") tile(100, x => {
                ctx.beginPath(); ctx.moveTo(x, gy); ctx.lineTo(x + 40, gy - 38); ctx.lineTo(x + 80, gy); ctx.fill()
                ctx.fillStyle = "#ffffff"
                ctx.beginPath(); ctx.moveTo(x + 30, gy - 28); ctx.lineTo(x + 40, gy - 38); ctx.lineTo(x + 50, gy - 28); ctx.fill()
                ctx.fillStyle = col
            })
        }
    }

    function trainerX() { return Math.round(width * 0.58) }

    // The leader follows behind (to the left), facing right like the trainer.
    Item {
        id: mine
        property real dx: 0
        property real dy: 0
        visible: scene.leader > 0 || scene.replaying
        transform: Translate { x: mine.dx; y: mine.dy }
        width: 40; height: 40
        x: scene.trainerX() - width - 2
        y: scene.height - scene.groundH + 5 - height + (scene.frame % 2 ? 0 : 1)
        PokeSprite {
            anchors.fill: parent
            cache: scene.cache
            species: scene.round ? scene.round.species : scene.leader
            shiny: scene.round ? false : scene.shiny
            playing: scene.live
            transform: Scale { origin.x: 20; xScale: -1 }     // the sprites face left
        }
    }

    // ---- an encounter: "!" over the trainer, the wild one hops in on the right, then a ball or it runs off ----
    property double shownT: 0
    property string act: ""              // "", "meet", "ball", "away"
    function play() {
        const e = event
        if (replaying) return
        if (!live || !e || !e.t || e.t === shownT || Date.now() - e.t > 1800000) return
        if (["encounter", "caught", "fled", "hatched"].indexOf(e.type) < 0) return
        shownT = e.t
        act = "meet"
        actTimer.restart()
    }
    onEventChanged: play()
    onLiveChanged: if (live) { Qt.callLater(playBattle); Qt.callLater(play) }
    Timer {
        id: actTimer
        interval: 1600
        onTriggered: {
            if (scene.act === "meet") {
                scene.act = scene.event.type === "caught" ? "ball" : scene.event.type === "hatched" ? "" : "away"
                if (scene.act) restart()
            } else scene.act = ""
        }
    }
    Text {
        visible: scene.act === "meet"
        x: scene.trainerX() + 4
        y: scene.height - scene.groundH - 46
        text: scene.event && scene.event.type === "hatched" ? "♥" : "!"
        font.pixelSize: 16
        font.weight: Font.Black
        color: "#ffffff"
        style: Text.Outline
        styleColor: "#20242c"
    }
    Item {
        id: wild
        visible: scene.act === "meet" || scene.act === "away"
        width: 40; height: 40
        x: scene.act === "away" ? scene.width + 10 : scene.trainerX() + 34
        y: scene.height - scene.groundH + 5 - height
        Behavior on x { NumberAnimation { duration: 900; easing.type: Easing.InQuad } }
        PokeSprite {
            anchors.fill: parent
            cache: scene.cache
            species: scene.event && scene.event.species ? scene.event.species : 0
            shiny: !!(scene.event && scene.event.shiny)
            playing: wild.visible
            transform: Scale { origin.x: 20; xScale: scene.act === "away" ? -1 : 1 }
        }
    }
    Canvas {
        id: ball
        visible: scene.act === "ball"
        width: 12; height: 12
        x: scene.trainerX() + 48
        y: scene.height - scene.groundH - 10
        onVisibleChanged: if (visible) requestPaint()
        SequentialAnimation on rotation {
            running: ball.visible
            loops: 3
            NumberAnimation { to: -25; duration: 120 }
            NumberAnimation { to: 25; duration: 240 }
            NumberAnimation { to: 0; duration: 120 }
        }
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, 12, 12)
            ctx.beginPath(); ctx.arc(6, 6, 5.5, Math.PI, 0); ctx.fillStyle = "#e3350d"; ctx.fill()
            ctx.beginPath(); ctx.arc(6, 6, 5.5, 0, Math.PI); ctx.fillStyle = "#f4f4f4"; ctx.fill()
            ctx.fillStyle = "#20242c"; ctx.fillRect(0, 5.4, 12, 1.2)
            ctx.beginPath(); ctx.arc(6, 6, 1.8, 0, 2 * Math.PI); ctx.fillStyle = "#f4f4f4"; ctx.fill()
            ctx.lineWidth = 0.8; ctx.strokeStyle = "#20242c"; ctx.stroke()
        }
    }

    // ---- a gym battle replayed (trainer.js replaySteps): yours on the left, the gym's on the right, the loser drops ----
    property double battleShownT: 0
    property var steps: []
    property int stepI: -1
    readonly property var step: stepI >= 0 && stepI < steps.length ? steps[stepI] : null
    readonly property bool replaying: !!step
    readonly property var round: step && step.phase !== "end" && battle && battle.rounds ? battle.rounds[step.round] : null
    function playBattle() {
        const b = battle
        if (!live || !b || !b.t || b.t === battleShownT || Date.now() - b.t > 1800000 || !b.rounds || !b.rounds.length) return
        battleShownT = b.t
        act = ""
        steps = T.replaySteps(b.rounds)
        stepI = 0
        enter()
    }
    onBattleChanged: playBattle()
    Timer {
        id: stepTimer
        onTriggered: {
            scene.stepI++
            if (scene.stepI < scene.steps.length) scene.enter()
            else { scene.stepI = -1; mine.dx = 0; mine.dy = 0; mine.opacity = 1 }
        }
    }
    function enter() {
        const st = step, r = round
        stepTimer.interval = st.ms
        stepTimer.restart()
        if (st.phase === "meet") {
            mine.dx = 0; mine.dy = 0; mine.opacity = 1
            foe.dy = 0; foe.opacity = 1
            foeIn.restart()
        } else if (st.phase === "end") { mine.dx = 0; mine.dy = 0; mine.opacity = 1 }
        else if (st.phase === "clash") clash.restart()
        else if (st.phase === "result") {
            const loser = r.won ? foe : mine
            drop.target = loser
            fade.target = loser
            fall.restart()
        }
    }
    NumberAnimation { id: foeIn; target: foe; property: "dx"; from: 70; to: 0; duration: 380; easing.type: Easing.OutQuad }
    ParallelAnimation {
        id: clash
        SequentialAnimation {
            NumberAnimation { target: mine; property: "dx"; to: 12; duration: 160; easing.type: Easing.InQuad }
            NumberAnimation { target: mine; property: "dx"; to: 0; duration: 220 }
        }
        SequentialAnimation {
            NumberAnimation { target: foe; property: "dx"; to: -12; duration: 160; easing.type: Easing.InQuad }
            NumberAnimation { target: foe; property: "dx"; to: 0; duration: 220 }
        }
    }
    ParallelAnimation {
        id: fall
        NumberAnimation { id: drop; property: "dy"; from: 0; to: 16; duration: 480; easing.type: Easing.InQuad }
        NumberAnimation { id: fade; property: "opacity"; from: 1; to: 0; duration: 480 }
    }
    Item {
        id: foe
        property real dx: 0
        property real dy: 0
        visible: !!scene.round
        width: 40; height: 40
        x: scene.trainerX() + 34
        y: scene.height - scene.groundH + 5 - height
        transform: Translate { x: foe.dx; y: foe.dy }
        PokeSprite {
            anchors.fill: parent
            cache: scene.cache
            species: scene.round ? scene.round.gym : 0
            playing: foe.visible
        }
    }
    // a mark per round: ✓ won, ✗ lost, · not yet
    Row {
        visible: scene.replaying
        x: 8; y: 6
        spacing: 3
        Repeater {
            model: scene.battle && scene.battle.rounds ? scene.battle.rounds : []
            Text {
                required property var modelData
                required property int index
                readonly property bool shown: !!scene.step && (index < scene.step.round
                    || (index === scene.step.round && (scene.step.phase === "result" || scene.step.phase === "end")))
                text: !shown ? "·" : modelData.won ? "✓" : "✗"
                color: !shown ? "#ffffff" : modelData.won ? "#7be07b" : "#ff7a6a"
                font.pixelSize: 13
                font.weight: Font.Black
                style: Text.Outline
                styleColor: "#20242c"
            }
        }
    }
    Text {
        visible: scene.replaying && scene.step.phase === "end"
        anchors.horizontalCenter: parent.horizontalCenter
        y: 8
        text: !scene.battle ? "" : scene.battle.type === "badge"
            ? "🏅 " + (Routes.route(scene.battle.route) ? Routes.route(scene.battle.route).name : "") + " Badge!"
            : (Routes.route(scene.battle.route) ? Routes.route(scene.battle.route).name + " Gym: " : "") + "lost"
        font.pixelSize: 14
        font.weight: Font.Black
        color: "#ffffff"
        style: Text.Outline
        styleColor: "#20242c"
    }

    // the team is resting (Provider.resting): a pill over the scene, the trainer stands still
    Rectangle {
        visible: scene.resting && !scene.replaying
        anchors.horizontalCenter: parent.horizontalCenter
        y: 6
        width: restText.implicitWidth + 16
        height: 20
        radius: 10
        color: "#a020242c"
        Text {
            id: restText
            anchors.centerIn: parent
            text: "Zz Resting"
            font.pixelSize: 11
            font.weight: Font.DemiBold
            color: "#ffffff"
        }
    }
}
