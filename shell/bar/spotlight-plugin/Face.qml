// Bar Settings face (menubar's Spotlight plugin; symlinked into spotlight/plugins/menubar). Grows to 70 % of the screen.
// Left: the selected monitor's desktop (the current wallpaper) with its bar drawn like menubar draws it, and a shelf of
// the modules that aren't on it. Drag pills along the bar to reorder (the half you drop in = left / right group), from
// the shelf onto the bar to add, off the bar onto the shelf to remove. Right: every monitor (pick one to edit, switch its
// bar on / off) and the notification server switch.
// Edits ~/.config/menubar/settings.json (or $MENUBAR_SETTINGS); menubar watches the file and applies it live.
// The desktop preview is its own layer (`desk`) so widgets can be placed on it later.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "settings.js" as S
import "modules.js" as M

FocusScope {
    id: face
    property var api: null
    readonly property var c: api ? api.colors : ({})
    readonly property string font: api ? api.font : ""
    readonly property string mono: api ? api.monoFont : "JetBrainsMono Nerd Font"
    readonly property string home: Quickshell.env("HOME")
    readonly property string path: Quickshell.env("MENUBAR_SETTINGS") || home + "/.config/menubar/settings.json"
    readonly property string wallpaper: "file://" + home + "/.cache/hypr-wallpaper-current"
    property real screenW: Screen.width || 2560
    property real screenH: Screen.height || 1440
    implicitWidth: Math.round(screenW * 0.7)
    implicitHeight: Math.round(screenH * 0.7) - 57
    focus: true

    // ---- monitors (hyprctl) ----
    property var monitors: []
    property string mon: ""                       // the monitor being edited
    readonly property var monInfo: monitors.find(m => m.name === mon) || ({ width: 2560, height: 1440 })
    Process {
        running: true
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    // logical size: rotated monitors (transform 1/3/5/7) swap width and height
                    const m = JSON.parse(text).map(x => Object.assign({}, x, (x.transform % 2) ? { width: x.height, height: x.width } : {}))
                                              .sort((a, b) => a.x - b.x || a.y - b.y)
                    face.monitors = m
                    if (!face.mon && m.length) face.mon = (m.find(x => x.focused) || m[0]).name
                } catch (e) {}
            }
        }
    }

    // ---- settings ----
    property var raw: null
    readonly property var st: S.normalize(raw, mon)
    FileView {
        id: fv
        path: face.path
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { face.raw = JSON.parse(text()) } catch (e) {} }
    }
    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", face.path.replace(/\/[^/]*$/, "")])
    function save(n) { raw = S.normalize(n, mon); fv.setText(JSON.stringify(raw, null, 2) + "\n") }

    // ---- layout of the bar preview and the shelf (stage coordinates) ----
    readonly property var bar: st.bars[mon] || null
    readonly property real k: Math.min(1, desk.width / monInfo.width * 1.5)   // pill scale: a bit bigger than true size, to stay readable
    readonly property real pillH: 28 * k
    readonly property real gapX: 6 * k
    property var widths: ({})                     // module id -> pill width
    function w(id) { return id === "__gap" ? (widths[dragId] || 40) : (widths[id] || 40) }

    property string dragId: ""
    property bool dragFromBar: false
    property real dragX: 0
    property real dragY: 0
    property var target: null                     // { side, index } | "shelf" | null
    function withGap(list, side) {
        const l = list.filter(x => x !== dragId)
        if (dragId && target && target.side === side) l.splice(Math.min(target.index, l.length), 0, "__gap")
        return l
    }
    readonly property var viewLeft: bar ? withGap(bar.left, "left") : []
    readonly property var viewRight: bar ? withGap(bar.right, "right") : []
    readonly property var viewShelf: bar ? S.hidden(st, mon).filter(x => x !== dragId) : []

    function pos(id) {
        let i = viewLeft.indexOf(id)
        if (i >= 0) {
            let x = desk.x + 11 * k
            for (let j = 0; j < i; j++) x += w(viewLeft[j]) + gapX
            return { x: x, y: desk.y + 6 * k }
        }
        i = viewRight.indexOf(id)
        if (i >= 0) {
            let x = desk.x + desk.width - 11 * k - w(id)
            for (let j = viewRight.length - 1; j > i; j--) x -= w(viewRight[j]) + gapX
            return { x: x, y: desk.y + 6 * k }
        }
        i = viewShelf.indexOf(id)
        if (i >= 0) {
            const x0 = shelf.x + 16, right = shelf.x + shelf.width - 16
            let x = x0, y = shelf.y + 40
            for (let j = 0; j <= i; j++) {
                if (x + w(viewShelf[j]) > right && x > x0) { x = x0; y += pillH + 10 }
                if (j === i) return { x: x, y: y }
                x += w(viewShelf[j]) + 10
            }
        }
        return null
    }
    function onBar(id) { return !!bar && (bar.left.indexOf(id) >= 0 || bar.right.indexOf(id) >= 0) }
    function pillAt(x, y) {
        for (let i = 0; i < M.LIST.length; i++) {
            const id = M.LIST[i].id, p = pos(id)
            if (p && x >= p.x && x <= p.x + w(id) && y >= p.y && y <= p.y + pillH) return id
        }
        return ""
    }
    function targetAt() {
        const cx = dragX + w(dragId) / 2, cy = dragY + pillH / 2
        if (bar && cx >= desk.x && cx <= desk.x + desk.width && cy >= desk.y - 30 && cy <= desk.y + desk.height * 0.3) {
            const side = cx < desk.x + desk.width / 2 ? "left" : "right"
            const list = (side === "left" ? bar.left : bar.right).filter(x => x !== dragId)
            let index = 0
            list.forEach(id => { const p = pos(id); if (p && p.x + w(id) / 2 < cx) index++ })
            return { side: side, index: index }
        }
        if (cx >= shelf.x && cx <= shelf.x + shelf.width && cy >= shelf.y - 20 && cy <= shelf.y + shelf.height + 20) return "shelf"
        return null
    }
    function drop() {
        if (target === "shelf") { if (dragFromBar) save(S.remove(st, mon, dragId)) }
        else if (target && target.side) save(S.place(st, mon, dragId, target.side, target.index))
        dragId = ""
        target = null
    }
    property bool animate: false
    Timer { interval: 400; running: true; onTriggered: face.animate = true }
    property string now: Qt.formatDateTime(new Date(), "ddd dd MMM   HH:mm")
    Timer { interval: 10000; running: true; repeat: true; onTriggered: face.now = Qt.formatDateTime(new Date(), "ddd dd MMM   HH:mm") }

    // ---- pieces ----
    component Glyph: Text {
        property int cp: 0
        text: cp ? String.fromCodePoint(cp) : ""
        font.family: face.mono
        font.pixelSize: 15
        color: face.c.on_surface || "white"
    }
    component Switch: Rectangle {
        id: sw
        property bool checked: false
        signal toggled()
        width: 40; height: 22; radius: 11
        color: checked ? (face.c.primary || "white") : Qt.alpha(face.c.outline || "#888", swm.containsMouse ? 0.6 : 0.4)
        Behavior on color { ColorAnimation { duration: 140 } }
        Rectangle {
            y: 3; x: sw.checked ? sw.width - width - 3 : 3
            width: 16; height: 16; radius: 8
            color: sw.checked ? (face.c.on_primary || "black") : (face.c.on_surface || "white")
            Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2 } }
        }
        MouseArea { id: swm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sw.toggled() }
    }
    component Caption: Text {
        font.family: face.font; font.pixelSize: 11; font.letterSpacing: 1.2; font.weight: Font.DemiBold
        color: face.c.on_surface_variant || "grey"
    }

    // ---- left: desktop preview + shelf ----
    Item {
        id: stage
        x: 20; y: 20
        width: face.width - 40 - side.width - 20
        height: face.height - 40

        ClippingRectangle {
            id: desk
            readonly property real aspect: face.monInfo.height / face.monInfo.width
            x: Math.round((stage.width - width) / 2)
            width: Math.min(stage.width, (stage.height - 150 - 16) / aspect)
            height: width * aspect
            radius: 16
            color: Qt.alpha(face.c.on_surface || "white", 0.06)
            border.width: 1
            border.color: Qt.alpha(face.c.on_surface || "white", 0.12)
            Image {
                anchors.fill: parent
                source: face.wallpaper
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                sourceSize.width: 1600
            }
            // the bar band lights up while a pill is dragged over it
            Rectangle {
                width: parent.width; height: 34 * face.k + 10
                color: Qt.alpha(face.c.primary || "white", face.dragId && face.target && face.target.side ? 0.18 : 0)
                Behavior on color { ColorAnimation { duration: 120 } }
            }
            Rectangle {   // middle of the bar: where left turns into right
                visible: !!face.dragId && !!face.target && !!face.target.side
                x: parent.width / 2; width: 1; height: 34 * face.k + 10
                color: Qt.alpha(face.c.primary || "white", 0.6)
            }
            Rectangle {   // a monitor without a bar
                visible: !face.bar && face.mon !== ""
                anchors.centerIn: parent
                width: 300; height: 120; radius: 20
                color: Qt.alpha(face.c.surface || "black", 0.82)
                Column {
                    anchors.centerIn: parent
                    spacing: 12
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "No bar on this monitor"; font.family: face.font; font.pixelSize: 14; color: face.c.on_surface || "white" }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: addT.implicitWidth + 32; height: 36; radius: 18
                        color: addM.containsMouse ? Qt.alpha(face.c.on_surface || "white", 0.18) : Qt.alpha(face.c.on_surface || "white", 0.10)
                        Text { id: addT; anchors.centerIn: parent; text: "Add a bar"; font.family: face.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: face.c.on_surface || "white" }
                        MouseArea { id: addM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: face.save(S.setBar(face.st, face.mon, true)) }
                    }
                }
            }
        }

        Rectangle {
            id: shelf
            y: desk.height + 16
            width: Math.max(desk.width, Math.min(stage.width, 640))
            x: Math.round((stage.width - width) / 2)
            height: stage.height - y
            radius: 16
            color: Qt.alpha(face.c.on_surface || "white", face.target === "shelf" ? 0.12 : 0.05)
            border.width: face.target === "shelf" ? 1 : 0
            border.color: Qt.alpha(face.c.primary || "white", 0.6)
            Behavior on color { ColorAnimation { duration: 120 } }
            Caption {
                x: 16; y: 14
                text: !face.bar ? "" : face.viewShelf.length || face.dragFromBar && face.dragId ? "NOT ON THIS BAR  ·  DRAG ONTO THE BAR TO ADD, DOWN HERE TO REMOVE"
                                                                                                : "EVERY MODULE IS ON THIS BAR  ·  DRAG ONE DOWN HERE TO REMOVE IT"
            }
        }

        // the gap a dragged pill would drop into
        Rectangle {
            readonly property var p: face.dragId ? (face.pos("__gap")) : null
            visible: !!p
            x: p ? p.x : 0; y: p ? p.y : 0
            width: face.w("__gap"); height: face.pillH; radius: 10 * face.k
            color: Qt.alpha(face.c.primary || "white", 0.12)
            border.width: 1; border.color: Qt.alpha(face.c.primary || "white", 0.7)
        }

        // every module as a pill, wherever it is (bar left / bar right / shelf / under the cursor)
        Repeater {
            model: M.LIST
            Rectangle {
                id: pill
                required property var modelData
                readonly property string mid: modelData.id
                readonly property bool dragging: face.dragId === mid
                readonly property bool onShelf: dragging ? !face.dragFromBar : !face.onBar(mid)
                readonly property var p: dragging ? null : face.pos(mid)
                visible: dragging || p !== null
                x: dragging ? face.dragX : p ? p.x : 0
                y: dragging ? face.dragY : p ? p.y : 0
                z: dragging ? 10 : 1
                Behavior on x { enabled: face.animate && !pill.dragging; NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
                Behavior on y { enabled: face.animate && !pill.dragging; NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
                scale: dragging ? 1.08 : 1
                Behavior on scale { NumberAnimation { duration: 140 } }
                width: content.implicitWidth + 24 * face.k
                height: face.pillH
                onWidthChanged: { const o = Object.assign({}, face.widths); o[mid] = width; face.widths = o }
                radius: 10 * face.k
                // the bar's pill look (core/Pill.qml): dark base, accent outline
                color: Qt.alpha(face.c.surface || "black", dragging ? 0.9 : 0.62)
                border.width: 1
                border.color: Qt.alpha(face.c.primary || "white", dragging ? 0.9 : 0.45)
                Row {
                    id: content
                    anchors.centerIn: parent
                    spacing: 7 * face.k
                    Glyph { cp: pill.modelData.glyph; font.pixelSize: 13 * face.k; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        visible: text !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        // on the shelf: the module's name; on the bar: what the pill shows
                        text: pill.onShelf ? pill.modelData.name : pill.modelData.sample === "CLOCK" ? face.now : pill.modelData.sample || ""
                        font.family: !pill.onShelf && (pill.modelData.id === "cava" || pill.modelData.id === "workspaces") ? face.mono : face.font
                        font.pixelSize: 13 * face.k
                        font.weight: Font.DemiBold
                        color: face.c.on_surface || "white"
                    }
                }
            }
        }

        MouseArea {
            id: dragArea
            anchors.fill: parent
            z: 20
            hoverEnabled: true
            property string pressId: ""
            property real px: 0
            property real py: 0
            property real offX: 0
            property real offY: 0
            readonly property string hoverId: containsMouse && !face.dragId ? face.pillAt(mouseX, mouseY) : ""
            cursorShape: face.dragId ? Qt.ClosedHandCursor : hoverId ? Qt.OpenHandCursor : Qt.ArrowCursor
            onPressed: m => {
                const id = face.bar ? face.pillAt(m.x, m.y) : ""
                if (!id) { m.accepted = false; return }
                const p = face.pos(id)
                pressId = id; px = m.x; py = m.y; offX = m.x - p.x; offY = m.y - p.y
            }
            onPositionChanged: m => {
                if (!pressId) return
                if (!face.dragId && Math.abs(m.x - px) + Math.abs(m.y - py) > 5) {
                    face.dragFromBar = face.onBar(pressId)
                    face.dragX = m.x - offX; face.dragY = m.y - offY
                    face.dragId = pressId
                }
                if (face.dragId) {
                    face.dragX = m.x - offX; face.dragY = m.y - offY
                    face.target = face.targetAt()
                }
            }
            onReleased: { if (face.dragId) face.drop(); pressId = "" }
            onCanceled: { face.dragId = ""; face.target = null; pressId = "" }
        }
    }

    // ---- right: monitors + other settings ----
    Column {
        id: side
        x: face.width - width - 20; y: 20
        width: Math.max(320, Math.min(420, face.width * 0.24))
        spacing: 10

        Text { text: "Bar"; font.family: face.font; font.pixelSize: 22; font.weight: Font.Bold; color: face.c.on_surface || "white" }
        Text {
            width: parent.width; wrapMode: Text.Wrap
            text: "Pick a monitor to edit its bar. Drag the pills to arrange it."
            font.family: face.font; font.pixelSize: 12; color: face.c.on_surface_variant || "grey"
        }
        Item { width: 1; height: 6 }
        Caption { text: "MONITORS" }
        Repeater {
            model: face.monitors
            Rectangle {
                id: card
                required property var modelData
                readonly property bool sel: modelData.name === face.mon
                readonly property bool hasBar: !!face.st.bars[modelData.name]
                width: side.width; height: 84; radius: 16
                color: sel ? Qt.alpha(face.c.on_surface || "white", 0.12) : cm.containsMouse ? Qt.alpha(face.c.on_surface || "white", 0.08) : Qt.alpha(face.c.on_surface || "white", 0.04)
                border.width: sel ? 1.5 : 0
                border.color: Qt.alpha(face.c.primary || "white", 0.8)
                Behavior on color { ColorAnimation { duration: 120 } }
                MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: face.mon = card.modelData.name }
                ClippingRectangle {
                    id: thumb
                    x: 12; anchors.verticalCenter: parent.verticalCenter
                    height: 60; width: height * card.modelData.width / card.modelData.height
                    radius: 8
                    color: "black"
                    Image { anchors.fill: parent; source: face.wallpaper; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 240 }
                    Rectangle { visible: card.hasBar; x: 3; y: 3; width: parent.width - 6; height: 5; radius: 2.5; color: Qt.alpha(face.c.surface || "black", 0.85) }
                }
                Column {
                    anchors { left: thumb.right; leftMargin: 12; right: bsw.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    spacing: 3
                    Text { width: parent.width; elide: Text.ElideRight; text: card.modelData.model || card.modelData.name; font.family: face.font; font.pixelSize: 14; font.weight: Font.DemiBold; color: face.c.on_surface || "white" }
                    Text { width: parent.width; elide: Text.ElideRight; text: card.modelData.name + "  ·  " + card.modelData.width + "×" + card.modelData.height; font.family: face.font; font.pixelSize: 11; color: face.c.on_surface_variant || "grey" }
                    Text { text: card.hasBar ? "Has a bar" : "No bar"; font.family: face.font; font.pixelSize: 11; color: card.hasBar ? (face.c.primary || "white") : (face.c.on_surface_variant || "grey") }
                }
                Switch {
                    id: bsw
                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                    checked: card.hasBar
                    onToggled: { face.mon = card.modelData.name; face.save(S.setBar(face.st, card.modelData.name, !card.hasBar)) }
                }
            }
        }
        Item { width: 1; height: 10 }
        Caption { text: "NOTIFICATIONS" }
        Rectangle {
            width: side.width; height: 64; radius: 16
            color: Qt.alpha(face.c.on_surface || "white", 0.04)
            Column {
                x: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                width: parent.width - 80
                Text { text: "Show notifications in the bar"; font.family: face.font; font.pixelSize: 14; color: face.c.on_surface || "white" }
                Text { width: parent.width; elide: Text.ElideRight; text: face.st.notifications.server ? "menubar shows popups and keeps a history" : "Off: mako shows them"; font.family: face.font; font.pixelSize: 11; color: face.c.on_surface_variant || "grey" }
            }
            Switch {
                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                checked: face.st.notifications.server
                onToggled: {
                    const on = !face.st.notifications.server
                    // only one program can own the notification bus: stop mako first, start it again when switching back
                    Quickshell.execDetached(["sh", "-c", on ? "pkill -x mako; true" : "sleep 1; pgrep -x mako >/dev/null || setsid -f mako"])
                    const n = JSON.parse(JSON.stringify(face.st))
                    n.notifications.server = on
                    face.save(n)
                }
            }
        }
    }
}
