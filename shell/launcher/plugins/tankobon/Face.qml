// Tankobon panel: your library on the left (Continue · Anime · Manga · Recent · Calendar, or search results while
// you type in the bar), the selected show on the right: its hero art, facts, actions, and its seasons → episodes or
// volumes → chapters as a folding tree. Everything is read through `tankobon-query`; everything that acts opens a
// `tankobon://` link (Get… opens Tankobon's Get sheet: nothing downloads from here). Logic: panel.js. Design:
// docs/superpowers/specs/2026-12-06-tankobon-panel-design.md.
import QtQuick
import Quickshell.Widgets
import "../../core"
import "panel.js" as P
import "tankobon.js" as T

FocusScope {
    id: face
    property var api: null
    property string arg: ""                 // "anime:-42" opens on that show, "calendar" on that tab
    readonly property var c: api ? api.colors : ({})
    readonly property string font: api ? api.font : ""
    readonly property real k: api ? api.textScale : 1
    readonly property var tk: api ? api.provider("tankobon") : null
    readonly property string bin: tk ? tk.bin : "tankobon-query"
    implicitWidth: 1100
    implicitHeight: 640

    // Spotlight's bar is this panel's search box.
    readonly property string barHint: "Search Tankobon: shows, episodes, commands, MyAnimeList"
    readonly property var guideKeys: [
        { keys: ["↑", "↓"], text: "Move" }, { keys: ["Tab"], text: "List ⇄ episodes" },
        { keys: ["→", "←"], text: "Open / close a season or volume" }, { keys: ["Enter"], text: "Play, read, or open the show" },
        { keys: ["Ctrl", "Enter"], text: "The show's page in Tankobon" }, { keys: ["Ctrl", "1…5"], text: "Tabs" },
        { keys: ["Ctrl", "O"], text: "Open the folder" }, { keys: ["Ctrl", "G"], text: "Get… (Tankobon's Get sheet)" },
        { keys: ["Ctrl", "M"], text: "MyAnimeList" }, { keys: ["Esc"], text: "Back" }
    ]

    // ---- state ----
    property string tab: "continue"
    property var tabRows: ({})             // tab → rows
    property string query: ""
    property var searchRes: null
    property var malRes: null
    property string malKind: "anime"
    property var rows: []                   // the list now shown
    property int li: -1                     // its selected row
    property string col: "list"             // "list" or "tree": where the keys go
    property var show: null                 // { kind, id, detailKind, title, … }
    property var details: ({})              // "dk:id" → detail item
    property var contentsOf: ({})           // "dk:id" → contents answer
    property var openOf: ({})               // "dk:id" → open groups
    property int ti: -1                     // the tree's selected row
    readonly property string showKey: show ? show.detailKind + ":" + show.id : ""
    readonly property var detail: showKey ? details[showKey] || null : null
    readonly property var contents: showKey ? contentsOf[showKey] || null : null
    readonly property var tree: contents ? P.treeRows(contents, openOf[showKey] || {}) : []
    readonly property var chips: show ? P.actions(show, detail || {}) : []
    property real now: Date.now() / 1000

    // ---- talking to tankobon-query ----
    function shq(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    // Several calls in one job: their answers in order, split by a marker line (an answer may span lines).
    readonly property string cutLine: "--8<-- tankobon --8<--"
    function multi(calls) { return ["sh", "-c", calls.map(cl => cl.map(shq).join(" ")).join("; echo; echo " + shq(cutLine) + "; ")] }
    function answers(out) { return String(out).split("\n" + cutLine + "\n").map(a => T.parse(a)) }

    function loadTab(t) {
        tab = t
        if (query) return
        rows = tabRows[t] || []
        li = P.step(rows, -1, 1)
        listJob.request(t, multi(P.tabCalls(bin, t)))
        if (li >= 0) pick(rows[li])
    }
    function pick(r) {
        if (!r || !r.selectable) return
        const s = r.show ? r.show : r.kind !== undefined && r.id !== undefined ? r : null
        if (!s) return
        if (show && show.kind === s.kind && show.id === s.id) return
        show = { kind: s.kind, id: s.id, detailKind: P.detailKind(s.kind), title: r.title, alt: r.alt || "", cover: r.cover || "" }
        ti = -1
        showWait.restart()
    }
    function loadShow() {
        if (!show) return
        const key = showKey
        if (details[key] === undefined) detailJob.request(key, [bin, "detail", show.detailKind, String(show.id)])
        if (contentsOf[key] === undefined) contentsJob.request(key, [bin, "contents", show.detailKind, String(show.id)])
    }
    function put(map, key, val) { const n = Object.assign({}, map); n[key] = val; return n }

    // The bar.
    function barText(text) {
        query = text.trim()
        malRes = null
        malWait.stop()
        if (!query) { searchRes = null; loadTab(tab); return }
        const q = T.mode(query, true)
        malKind = q.mode === "mal" ? q.kind : "anime"
        const words = q.mode === "mal" ? q.text : q.mode === "commands" ? q.text : query
        if (q.mode === "mal" || q.mode === "commands") searchRes = { v: 1, items: [], target: null }
        if (words && q.mode !== "mal" && q.mode !== "commands") searchJob.request(query, [bin, "search", query, "--limit", "12"])
        malWait.restart()
        rebuildSearch()
    }
    function rebuildSearch() {
        const q = T.mode(query, true)
        rows = P.searchList(q.mode === "commands" || q.mode === "mal" ? q.text || query : query, searchRes, malRes, malKind)
        const keep = li >= 0 && li < rows.length && rows[li].selectable ? li : P.step(rows, -1, 1)
        li = keep
        if (li >= 0) pick(rows[li])
    }
    function barSubmit(text) { enter(false); return false }
    function barKey(e) {
        const ctrl = e.modifiers & Qt.ControlModifier
        const enterKey = e.key === Qt.Key_Return || e.key === Qt.Key_Enter
        if (enterKey) { enter(!!ctrl); return true }
        if (ctrl && e.key >= Qt.Key_1 && e.key <= Qt.Key_5) { loadTab(P.TABS[e.key - Qt.Key_1].id); return true }
        if (ctrl && e.key === Qt.Key_O) { chip("folder0") || chip("server-folder"); return true }
        if (ctrl && e.key === Qt.Key_G) { chip("get"); return true }
        if (ctrl && e.key === Qt.Key_M) { chip("mal"); return true }
        if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) { switchCol(); return true }
        if (e.key === Qt.Key_Down || e.key === Qt.Key_Up) { move(e.key === Qt.Key_Down ? 1 : -1); return true }
        if (e.key === Qt.Key_Right && (col === "tree" || !query)) { right(); return true }
        if (e.key === Qt.Key_Left && (col === "tree" || !query)) { left(); return true }
        if (e.key === Qt.Key_Escape && col === "tree") { col = "list"; return true }
        return false
    }
    Keys.onPressed: e => { if (barKey(e)) e.accepted = true }

    function switchCol() {
        if (col === "list" && tree.length) { col = "tree"; if (ti < 0) ti = firstLeafOrGroup() }
        else col = "list"
    }
    function firstLeafOrGroup() {
        const i = tree.findIndex(r => r.depth && r.state !== "watched" && r.state !== "read" && !r.missing)
        return i >= 0 ? i : P.step(tree, -1, 1)
    }
    function move(d) {
        if (col === "list") { const j = P.step(rows, li, d); if (j >= 0) { li = j; pick(rows[j]) } }
        else { const j = P.step(tree, ti, d); if (j >= 0) ti = j }
    }
    function setOpen(key, val) {
        const cur = openOf[showKey] || {}
        if (!!cur[key] === val) return
        openOf = put(openOf, showKey, P.toggle(cur, key))
    }
    function right() {
        if (col === "list") { if (tree.length) { col = "tree"; if (ti < 0) ti = firstLeafOrGroup() } return }
        const r = tree[ti]
        if (r && r.group) {
            if (!r.open) setOpen(r.group, true)
            else if (tree[ti + 1] && tree[ti + 1].depth) ti = ti + 1
        }
    }
    function left() {
        if (col === "list") { if (!query) loadTab(P.TABS[(P.TABS.findIndex(t => t.id === tab) + P.TABS.length - 1) % P.TABS.length].id); return }
        const r = tree[ti]
        if (!r) { col = "list"; return }
        if (r.depth) { for (let j = ti - 1; j >= 0; j--) if (tree[j].group) { ti = j; break } return }
        if (r.open) setOpen(r.group, false)
        else col = "list"
    }
    function enter(ctrl) {
        if (col === "tree") {
            const r = tree[ti]
            if (!r) return
            if (ctrl && show) { go("tankobon://" + (show.kind === "anime" ? "anime" : "series") + "/" + show.id); return }
            if (r.route) go(r.route)
            return
        }
        const r = rows[li]
        if (!r || !r.selectable) return
        if (r.url && ctrl) { api.openUrl(r.url); api.close(); return }
        if (r.route && !(r.kind !== undefined && r.id !== undefined)) { go(r.route); return }
        if (ctrl) { go("tankobon://" + (r.kind === "anime" ? "anime" : "series") + "/" + r.id); return }
        if (tree.length) { col = "tree"; ti = firstLeafOrGroup() }
        else if (r.next) go(r.next)
    }
    function go(route) { if (tk) api.run([tk.opener, route]); api.close() }
    function chip(id) {
        const a = chips.find(x => x.id === id)
        if (!a) return false
        doChip(a)
        return true
    }
    function doChip(a) {
        if (a.route) go(a.route)
        else if (a.path) { api.run(["gio", "open", a.path]); api.close() }
        else if (a.url) { api.openUrl(a.url); api.close() }
    }

    Component.onCompleted: {
        const a = P.parseArg(arg)
        if (a && a.tab) tab = a.tab
        if (a && a.kind) pick({ kind: a.kind, id: a.id, title: "", selectable: true })
        loadTab(tab)
    }

    Timer { id: showWait; interval: 90; onTriggered: face.loadShow() }
    Timer {
        id: malWait
        interval: 300
        onTriggered: {
            const q = T.mode(face.query, true)
            if (!face.query || q.mode === "commands") return
            if (q.mode === "mal" ? q.text : P.wantsMal(face.query, face.searchRes))
                malJob.request(face.query, [face.bin, "mal", face.malKind, q.mode === "mal" ? q.text : face.query, "--limit", "6"])
        }
    }
    Timer { interval: 60000; running: true; repeat: true; onTriggered: face.now = Date.now() / 1000 }

    LatestJob {
        id: listJob; limit: 5
        onResult: (t, out) => {
            const r = P.listRows(t, face.answers(out), face.now)
            face.tabRows = face.put(face.tabRows, t, r)
            if (t !== face.tab || face.query) return
            const keepKey = face.li >= 0 && face.rows[face.li] ? face.rows[face.li].key : ""
            face.rows = r
            const k = r.findIndex(x => x.key === keepKey)
            face.li = k >= 0 ? k : P.step(r, -1, 1)
            if (face.li >= 0) face.pick(r[face.li])
        }
    }
    LatestJob {
        id: searchJob; limit: 4
        onResult: (q, out) => { if (q === face.query) { face.searchRes = T.parse(out); face.rebuildSearch(); malWait.restart() } }
    }
    LatestJob {
        id: malJob; limit: 8
        onResult: (q, out) => { if (q === face.query) { face.malRes = T.parse(out); face.rebuildSearch() } }
    }
    LatestJob {
        id: detailJob; limit: 4
        onResult: (key, out) => { const r = T.parse(out); face.details = face.put(face.details, key, r.error ? { error: r.error } : r.item || {}) }
    }
    LatestJob {
        id: contentsJob; limit: 4
        onResult: (key, out) => {
            const r = T.parse(out)
            face.contentsOf = face.put(face.contentsOf, key, r)
            if (!r.error && !face.openOf[key]) face.openOf = face.put(face.openOf, key, P.defaultOpen(r))
        }
    }

    // ---- the left column: tabs and the list ----
    Item {
        id: left
        x: 0; y: 0; width: 380; height: parent.height

        Row {
            id: tabsRow
            x: 14; y: 12; spacing: 4
            visible: !face.query
            Repeater {
                model: P.TABS
                Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool on: face.tab === modelData.id
                    width: tl.implicitWidth + 18; height: 28; radius: 14
                    color: on ? Qt.alpha(face.c.primary, 0.22) : tm.containsMouse ? Qt.alpha(face.c.on_surface, 0.06) : "transparent"
                    Text {
                        id: tl
                        anchors.centerIn: parent
                        text: modelData.title
                        font.family: face.font; font.pixelSize: Math.round(13 * face.k); font.weight: parent.on ? Font.DemiBold : Font.Normal
                        color: parent.on ? face.c.primary : face.c.on_surface_variant
                    }
                    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; onClicked: face.loadTab(modelData.id) }
                }
            }
        }
        Text {
            x: 20; y: 16
            visible: !!face.query
            text: "Results"
            font.family: face.font; font.pixelSize: Math.round(13 * face.k); font.weight: Font.DemiBold
            color: face.c.on_surface_variant
        }

        ListView {
            id: list
            x: 8; y: 50; width: parent.width - 16; height: parent.height - y - 8
            clip: true
            model: face.rows
            currentIndex: face.li
            highlightFollowsCurrentItem: false
            boundsBehavior: Flickable.StopAtBounds
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
            delegate: Item {
                id: lr
                required property var modelData
                required property int index
                readonly property bool sel: index === face.li
                width: list.width
                height: modelData.header ? 30 : 52
                Text {
                    visible: !!lr.modelData.header
                    x: 12; anchors.bottom: parent.bottom; anchors.bottomMargin: 6
                    text: lr.modelData.title || ""
                    font.family: face.font; font.pixelSize: Math.round(11 * face.k); font.weight: Font.DemiBold
                    font.capitalization: Font.AllUppercase; font.letterSpacing: 0.6
                    color: face.c.on_surface_variant
                }
                Rectangle {
                    visible: !lr.modelData.header
                    anchors.fill: parent; anchors.margins: 2; radius: 10
                    color: lr.sel ? Qt.alpha(face.c.primary, face.col === "list" ? 0.22 : 0.10)
                         : lm.containsMouse ? Qt.alpha(face.c.on_surface, 0.05) : "transparent"
                    ClippingRectangle {   // covers get Tankobon's slightly rounded corners
                        x: 8; anchors.verticalCenter: parent.verticalCenter
                        width: 30; height: 42; radius: 4
                        color: Qt.alpha(face.c.on_surface, 0.06)
                        Image {
                            anchors.fill: parent
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize.width: 60
                            source: lr.modelData.cover ? "file://" + lr.modelData.cover : ""
                        }
                    }
                    Column {
                        x: 48; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 56
                        spacing: 2
                        Text {
                            width: parent.width; elide: Text.ElideRight
                            text: lr.modelData.title || ""
                            font.family: face.font; font.pixelSize: Math.round(14 * face.k)
                            color: face.c.on_surface
                        }
                        Text {
                            width: parent.width; elide: Text.ElideRight
                            visible: text !== ""
                            text: lr.modelData.note || ""
                            font.family: face.font; font.pixelSize: Math.round(12 * face.k)
                            color: face.c.on_surface_variant
                        }
                    }
                }
                MouseArea {
                    id: lm
                    anchors.fill: parent; hoverEnabled: true
                    enabled: !lr.modelData.header
                    onClicked: { face.col = "list"; face.li = lr.index; face.pick(lr.modelData) }
                    onDoubleClicked: { face.li = lr.index; face.enter(false) }
                }
            }
            Text {
                anchors.centerIn: parent
                visible: face.rows.length === 0
                width: parent.width - 40
                horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                text: face.query ? "Nothing found" : face.tab === "calendar" ? "Nothing airing this week" : "Loading…"
                font.family: face.font; font.pixelSize: Math.round(13 * face.k)
                color: face.c.on_surface_variant
            }
        }
    }
    Rectangle { x: left.width; y: 0; width: 1; height: parent.height; color: Qt.alpha(face.c.outline_variant || face.c.on_surface, 0.25) }

    // ---- the right column: hero, actions, the tree ----
    Item {
        id: right
        x: left.width + 1; y: 0; width: parent.width - x; height: parent.height
        clip: true
        visible: !!face.show

        Item {
            id: hero
            width: parent.width; height: 236
            Image {
                id: heroArt
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize.width: 1400
                source: P.heroArt(face.detail && !face.detail.error ? face.detail : face.show ? { cover: face.show.cover } : null)
                opacity: status === Image.Ready ? (face.detail && (face.detail.backdrop || face.detail.banner) ? 0.7 : 0.28) : 0
                Behavior on opacity { NumberAnimation { duration: 220 } }
            }
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.alpha(face.c.surface, 0.0) }
                    GradientStop { position: 0.55; color: Qt.alpha(face.c.surface, 0.35) }
                    GradientStop { position: 1.0; color: Qt.alpha(face.c.surface, 0.95) }
                }
            }
            ClippingRectangle {
                id: cover
                x: 22; y: hero.height - height - 14
                width: 112; height: 160; radius: 8
                color: "transparent"
                visible: coverImg.status === Image.Ready
                Image {
                    id: coverImg
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: 240
                    source: {
                        const d = face.detail && !face.detail.error ? face.detail : null
                        const p = d && (d.coverLarge || d.cover) || (face.show ? face.show.cover : "")
                        return p ? "file://" + p : ""
                    }
                }
            }
            Column {
                x: cover.visible ? cover.x + cover.width + 18 : 22
                y: hero.height - height - 16
                width: hero.width - x - 22
                spacing: 4
                Text {
                    width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                    text: face.detail && face.detail.title ? face.detail.title : face.show ? face.show.title : ""
                    font.family: face.font; font.pixelSize: Math.round(24 * face.k); font.weight: Font.DemiBold
                    color: face.c.on_surface
                }
                Text {
                    width: parent.width; elide: Text.ElideRight
                    visible: text !== ""
                    text: face.detail && face.detail.subtitle ? face.detail.subtitle : face.show ? face.show.alt : ""
                    font.family: face.font; font.pixelSize: Math.round(13 * face.k)
                    color: face.c.on_surface_variant
                }
                Text {
                    width: parent.width; elide: Text.ElideRight
                    visible: text !== ""
                    text: {
                        const d = face.detail && !face.detail.error ? face.detail : null
                        const bits = [P.facts(d, face.now)]
                        if (d && Array.isArray(d.genres) && d.genres.length) bits.push(d.genres.slice(0, 4).join(", "))
                        return bits.filter(x => x).join("   ·   ")
                    }
                    font.family: face.font; font.pixelSize: Math.round(13 * face.k)
                    color: face.c.on_surface
                }
                Flow {
                    width: parent.width; spacing: 6
                    topPadding: 6
                    Repeater {
                        model: face.chips
                        Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool primary: index === 0 && modelData.id === "next"
                            width: cl.implicitWidth + 22; height: 28; radius: 14
                            color: primary ? face.c.primary : cm.containsMouse ? Qt.alpha(face.c.on_surface, 0.14) : Qt.alpha(face.c.on_surface, 0.08)
                            Text {
                                id: cl
                                anchors.centerIn: parent
                                text: modelData.title
                                font.family: face.font; font.pixelSize: Math.round(12 * face.k); font.weight: Font.DemiBold
                                color: parent.primary ? face.c.on_primary : face.c.on_surface
                            }
                            MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: face.doChip(modelData) }
                        }
                    }
                }
            }
        }

        Text {
            id: synopsis
            x: 22; y: hero.height + 6; width: parent.width - 44
            visible: text !== ""
            text: face.detail && face.detail.synopsis ? face.detail.synopsis.replace(/\s+/g, " ") : ""
            wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
            font.family: face.font; font.pixelSize: Math.round(12 * face.k); lineHeight: 1.1
            color: face.c.on_surface_variant
        }

        ListView {
            id: treeView
            x: 12; y: (synopsis.visible ? synopsis.y + synopsis.height : hero.height) + 10
            width: parent.width - 24; height: parent.height - y - 8
            clip: true
            model: face.tree
            currentIndex: face.ti
            boundsBehavior: Flickable.StopAtBounds
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
            delegate: Rectangle {
                id: tr
                required property var modelData
                required property int index
                readonly property bool sel: index === face.ti && face.col === "tree"
                readonly property bool done: modelData.group ? modelData.done : modelData.state === "watched" || modelData.state === "read"
                width: treeView.width
                height: modelData.group ? 34 : 30
                radius: 8
                color: sel ? Qt.alpha(face.c.primary, 0.22) : trm.containsMouse ? Qt.alpha(face.c.on_surface, 0.05) : "transparent"
                Text {
                    id: mark
                    x: tr.modelData.group ? 10 : 30
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    text: tr.modelData.group ? (tr.modelData.open ? "▾" : "▸")
                        : tr.modelData.state === "in_progress" ? "▶" : tr.done ? "✓" : tr.modelData.missing ? "–" : "•"
                    font.family: face.font; font.pixelSize: Math.round(12 * face.k)
                    color: tr.modelData.state === "in_progress" ? face.c.primary : face.c.on_surface_variant
                }
                Text {
                    id: lab
                    x: mark.x + 20; anchors.verticalCenter: parent.verticalCenter
                    width: tr.modelData.group ? implicitWidth : 64
                    text: tr.modelData.label
                    font.family: face.font; font.pixelSize: Math.round((tr.modelData.group ? 14 : 13) * face.k)
                    font.weight: tr.modelData.group ? Font.DemiBold : Font.Normal
                    color: tr.done && !tr.modelData.group ? face.c.on_surface_variant : face.c.on_surface
                }
                Text {
                    x: lab.x + lab.width + 10; anchors.verticalCenter: parent.verticalCenter
                    width: note.x - x - 12; elide: Text.ElideRight
                    text: tr.modelData.title || ""
                    font.family: face.font; font.pixelSize: Math.round(13 * face.k)
                    color: tr.done ? face.c.on_surface_variant : face.c.on_surface
                    opacity: tr.modelData.missing ? 0.5 : 1
                }
                Text {
                    id: note
                    anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                    text: tr.modelData.note || ""
                    font.family: face.font; font.pixelSize: Math.round(12 * face.k)
                    color: face.c.on_surface_variant
                }
                MouseArea {
                    id: trm
                    anchors.fill: parent; hoverEnabled: true
                    onClicked: {
                        face.col = "tree"; face.ti = tr.index
                        if (tr.modelData.group) face.setOpen(tr.modelData.group, !tr.modelData.open)
                    }
                    onDoubleClicked: { face.col = "tree"; face.ti = tr.index; face.enter(false) }
                }
            }
            Text {
                anchors.centerIn: parent
                visible: face.tree.length === 0
                width: parent.width - 40
                horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                text: !face.contents ? "Loading…"
                    : face.contents.error && face.contents.error.kind === "usage" ? "This Tankobon can't list episodes yet (needs M209)"
                    : face.contents.error ? (face.contents.error.message || "Tankobon couldn't answer") : "Nothing here yet"
                font.family: face.font; font.pixelSize: Math.round(13 * face.k)
                color: face.c.on_surface_variant
            }
        }
    }
    Text {
        anchors.centerIn: right
        visible: !face.show
        text: "Pick a show"
        font.family: face.font; font.pixelSize: Math.round(14 * face.k)
        color: face.c.on_surface_variant
    }
}
