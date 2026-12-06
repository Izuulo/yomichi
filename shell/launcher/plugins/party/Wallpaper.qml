// A Box wallpaper, drawn here (no images): a vertical two-colour gradient plus a faint repeated motif, so sprites
// standing on it stay readable. 16 themes in the spec's order; the colours lean a little toward the matugen
// surface so every theme sits in the desktop's palette. Fills its parent.
import QtQuick

Item {
    id: wp
    property int theme: 0
    property var c: ({})
    property real radius: 0                   // rounded corners (the motif is clipped to them too)
    anchors.fill: parent

    readonly property var names: ["Forest", "City", "Desert", "Savanna", "Crag", "Volcano", "Snow", "Cave",
                                  "Beach", "Seafloor", "River", "Sky", "Stars", "Pokécenter", "Machine", "Simple"]
    // [top, bottom, motif ink] per theme
    readonly property var themes: [
        ["#4f8f57", "#24502e", "#e8ffd8"],   // Forest: leaves
        ["#62749a", "#2c3352", "#fff3c4"],   // City: lit windows
        ["#e6bd74", "#b47b3c", "#5a3512"],   // Desert: dunes
        ["#dcae58", "#8c6a2c", "#3e2a08"],   // Savanna: grass tufts
        ["#958a7e", "#4d453e", "#1c1814"],   // Crag: rocks
        ["#b94a30", "#43160f", "#ffc27a"],   // Volcano: embers and cracks
        ["#e4ecf5", "#9db3cc", "#3a5675"],   // Snow: flakes
        ["#5f5248", "#29221e", "#e8d9c6"],   // Cave: stalactites
        ["#74c7da", "#efd8a0", "#1f5a6a"],   // Beach: waves
        ["#2f7aa6", "#12355a", "#d8f4ff"],   // Seafloor: bubbles
        ["#64abc9", "#2c6a8a", "#e9fbff"],   // River: currents
        ["#92c9ef", "#dcf0fb", "#ffffff"],   // Sky: clouds
        ["#232a52", "#0a0c1e", "#fff8d8"],   // Stars: stars
        ["#f1aab4", "#d6707f", "#ffffff"],   // Pokécenter: crosses
        ["#6f7884", "#383e47", "#c8f0ff"],   // Machine: circuits
        ["#c9cdd5", "#9aa0ab", "#2a2e36"]    // Simple: stripes
    ]
    readonly property int t: Math.max(0, Math.min(15, theme | 0))
    readonly property color surface: c.surface_container || "#1d2024"
    function blend(col) { return Qt.tint(col, Qt.alpha(surface, 0.28)) }
    readonly property color main: blend(themes[t][0])          // the name plate's colour
    readonly property color low: blend(themes[t][1])
    readonly property color ink: themes[t][2]
    // dark text on light wallpapers, light text on dark ones
    readonly property color onMain: main.hslLightness > 0.6 ? "#1b1d22" : "#ffffff"

    Rectangle {
        anchors.fill: parent
        radius: wp.radius
        gradient: Gradient {
            GradientStop { position: 0; color: wp.main }
            GradientStop { position: 1; color: wp.low }
        }
    }

    Canvas {
        id: motif
        anchors.fill: parent
        opacity: 0.16
        renderStrategy: Canvas.Cooperative
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections {
            target: wp
            function onTChanged() { motif.requestPaint() }
            function onRadiusChanged() { motif.requestPaint() }
        }

        // a fixed pseudo-random number in [0, 1) for (i, salt), so the motif never jumps between repaints
        function r(i, salt) { const x = Math.sin(i * 12.9898 + salt * 78.233) * 43758.5453; return x - Math.floor(x) }

        onPaint: {
            const ctx = getContext("2d")
            const w = width, h = height
            ctx.reset()
            ctx.clearRect(0, 0, w, h)
            if (w <= 0 || h <= 0) return
            if (wp.radius > 0) { ctx.beginPath(); ctx.roundedRect(0, 0, w, h, wp.radius, wp.radius); ctx.clip() }
            ctx.fillStyle = wp.ink
            ctx.strokeStyle = wp.ink
            ctx.lineWidth = 2
            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            const T = wp.t
            let i, x, y
            if (T === 0) {                                   // Forest: scattered leaves with a vein
                for (i = 0; i < 46; i++) {
                    x = r(i, 1) * w; y = r(i, 2) * h
                    ctx.save(); ctx.translate(x, y); ctx.rotate(r(i, 3) * Math.PI * 2)
                    ctx.beginPath(); ctx.ellipse(-9, -4, 18, 8); ctx.fill()
                    ctx.restore()
                }
            } else if (T === 1) {                            // City: building blocks with window grids
                x = 0; i = 0
                while (x < w) {
                    const bw = 40 + r(i, 1) * 40, bh = h * (0.35 + r(i, 2) * 0.55)
                    ctx.globalAlpha = 0.45; ctx.fillRect(x, h - bh, bw - 6, bh)
                    ctx.globalAlpha = 1
                    for (let wy = h - bh + 8; wy < h - 8; wy += 14)
                        for (let wx = x + 6; wx < x + bw - 14; wx += 11)
                            if (r(wx + wy, i) > 0.35) ctx.fillRect(wx, wy, 5, 7)
                    x += bw; i++
                }
            } else if (T === 2 || T === 10) {                // Desert dunes / River currents: rolling curves
                const rows = T === 2 ? 6 : 9, amp = T === 2 ? 10 : 5, len = T === 2 ? 140 : 70
                for (i = 0; i < rows; i++) {
                    y = (i + 0.6) * h / rows
                    ctx.beginPath()
                    for (x = 0; x <= w; x += 6) {
                        const yy = y + Math.sin(x / len * Math.PI * 2 + i * 1.7) * amp
                        if (x === 0) ctx.moveTo(x, yy); else ctx.lineTo(x, yy)
                    }
                    ctx.lineWidth = T === 2 ? 3 : 2
                    ctx.stroke()
                }
            } else if (T === 3) {                            // Savanna: grass tufts
                for (i = 0; i < 60; i++) {
                    x = r(i, 1) * w; y = r(i, 2) * h
                    ctx.beginPath()
                    ctx.moveTo(x - 6, y - 10); ctx.lineTo(x, y)
                    ctx.moveTo(x, y - 13); ctx.lineTo(x, y)
                    ctx.moveTo(x + 6, y - 10); ctx.lineTo(x, y)
                    ctx.stroke()
                }
            } else if (T === 4 || T === 7) {                 // Crag rocks / Cave stalactites: triangles
                for (i = 0; i < (T === 4 ? 28 : 22); i++) {
                    const s = 12 + r(i, 3) * 26
                    x = r(i, 1) * w
                    y = T === 4 ? r(i, 2) * h : 0
                    const dir = T === 4 ? -1 : 1
                    const len = T === 4 ? s : s * (1.5 + r(i, 2) * 2)
                    ctx.beginPath()
                    ctx.moveTo(x - s / 2, y); ctx.lineTo(x + s / 2, y); ctx.lineTo(x + s * 0.1, y + dir * len)
                    ctx.closePath(); ctx.fill()
                    if (T === 7) {                           // the floor answers with stalagmites
                        ctx.beginPath()
                        ctx.moveTo(x - s / 2 + 20, h); ctx.lineTo(x + s / 2 + 20, h); ctx.lineTo(x + 20, h - len * 0.6)
                        ctx.closePath(); ctx.fill()
                    }
                }
            } else if (T === 5) {                            // Volcano: zigzag cracks and embers
                for (i = 0; i < 6; i++) {
                    x = r(i, 1) * w; y = h
                    ctx.beginPath(); ctx.moveTo(x, y)
                    for (let k = 0; k < 6; k++) { x += (r(i * 7 + k, 2) - 0.5) * 40; y -= h / 9; ctx.lineTo(x, y) }
                    ctx.stroke()
                }
                for (i = 0; i < 50; i++) { ctx.beginPath(); ctx.arc(r(i, 3) * w, r(i, 4) * h, 1.5 + r(i, 5) * 2.5, 0, Math.PI * 2); ctx.fill() }
            } else if (T === 6) {                            // Snow: six-armed flakes
                for (i = 0; i < 36; i++) {
                    x = r(i, 1) * w; y = r(i, 2) * h
                    const s = 4 + r(i, 3) * 7
                    ctx.beginPath()
                    for (let a = 0; a < 3; a++) {
                        const ang = a * Math.PI / 3
                        ctx.moveTo(x - Math.cos(ang) * s, y - Math.sin(ang) * s)
                        ctx.lineTo(x + Math.cos(ang) * s, y + Math.sin(ang) * s)
                    }
                    ctx.stroke()
                }
            } else if (T === 8) {                            // Beach: wave crests on the water half, shells on the sand
                for (i = 0; i < 5; i++) {
                    y = 14 + i * (h * 0.5 / 5)
                    for (x = (i % 2) * 30; x < w; x += 60) {
                        ctx.beginPath(); ctx.arc(x + 15, y, 12, Math.PI * 1.1, Math.PI * 1.9); ctx.stroke()
                    }
                }
                for (i = 0; i < 14; i++) {
                    x = r(i, 1) * w; y = h * (0.6 + r(i, 2) * 0.35)
                    ctx.beginPath(); ctx.arc(x, y, 5, Math.PI, 0); ctx.closePath(); ctx.fill()
                }
            } else if (T === 9) {                            // Seafloor: rising bubbles and weed
                for (i = 0; i < 40; i++) {
                    ctx.beginPath(); ctx.arc(r(i, 1) * w, r(i, 2) * h, 2 + r(i, 3) * 7, 0, Math.PI * 2); ctx.stroke()
                }
                for (i = 0; i < 9; i++) {
                    x = r(i, 4) * w
                    ctx.beginPath(); ctx.moveTo(x, h)
                    for (y = h; y > h * 0.55; y -= 8) ctx.lineTo(x + Math.sin(y / 9 + i) * 5, y)
                    ctx.lineWidth = 3; ctx.stroke(); ctx.lineWidth = 2
                }
            } else if (T === 11) {                           // Sky: puffy clouds
                for (i = 0; i < 9; i++) {
                    x = r(i, 1) * w; y = r(i, 2) * h * 0.9 + 10
                    const s = 10 + r(i, 3) * 10
                    ctx.beginPath()
                    ctx.arc(x, y, s, 0, Math.PI * 2)
                    ctx.arc(x + s, y - s * 0.4, s * 1.2, 0, Math.PI * 2)
                    ctx.arc(x + s * 2.1, y, s * 0.9, 0, Math.PI * 2)
                    ctx.fill()
                }
            } else if (T === 12) {                           // Stars: dots and four-point sparkles
                for (i = 0; i < 80; i++) { ctx.beginPath(); ctx.arc(r(i, 1) * w, r(i, 2) * h, 0.8 + r(i, 3) * 1.4, 0, Math.PI * 2); ctx.fill() }
                for (i = 0; i < 10; i++) {
                    x = r(i, 4) * w; y = r(i, 5) * h
                    const s = 6 + r(i, 6) * 6
                    ctx.beginPath(); ctx.moveTo(x - s, y); ctx.lineTo(x + s, y); ctx.moveTo(x, y - s); ctx.lineTo(x, y + s); ctx.stroke()
                }
            } else if (T === 13) {                           // Pokécenter: a lattice of plus crosses
                for (y = 18; y < h; y += 44)
                    for (x = (y / 44 % 2) * 30 + 18; x < w; x += 60) {
                        ctx.fillRect(x - 9, y - 3, 18, 6); ctx.fillRect(x - 3, y - 9, 6, 18)
                    }
            } else if (T === 14) {                           // Machine: circuit traces ending in pads
                for (i = 0; i < 18; i++) {
                    x = Math.round(r(i, 1) * w / 20) * 20; y = Math.round(r(i, 2) * h / 20) * 20
                    ctx.beginPath(); ctx.moveTo(x, y)
                    for (let k = 0; k < 4; k++) {
                        if ((k + i) % 2) x += (r(i, k + 3) > 0.5 ? 1 : -1) * 40
                        else y += (r(i, k + 7) > 0.5 ? 1 : -1) * 40
                        ctx.lineTo(x, y)
                    }
                    ctx.stroke()
                    ctx.beginPath(); ctx.arc(x, y, 4, 0, Math.PI * 2); ctx.fill()
                }
            } else {                                         // Simple: soft diagonal stripes
                ctx.lineWidth = 10
                for (x = -h; x < w; x += 34) { ctx.beginPath(); ctx.moveTo(x, h); ctx.lineTo(x + h, 0); ctx.stroke() }
            }
        }
    }
}
