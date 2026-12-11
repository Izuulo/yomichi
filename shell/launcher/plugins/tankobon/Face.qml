// Tankobon panel: your library on the left (Continue · Anime · Manga · Folders · Calendar, Folders holding
// Tankobon's library folders, or search results while you type in the bar), the selected show on the
// right: its hero art, facts and actions, then a seasons bar over episode thumbnails (anime) or Tankobon's volume
// layout with read volumes folded away (manga). Everything is read through `tankobon-query`; everything that acts
// opens a `tankobon://` link (Get… opens Tankobon's Get sheet: nothing downloads from here). Logic: panel.js.
// Design: docs/superpowers/specs/2026-12-06-tankobon-panel-design.md and …-panel-v2-design.md.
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
    readonly property bool lightScheme: c.surface !== undefined && Qt.color(c.surface).hslLightness > 0.5
    readonly property color green: lightScheme ? "#1e8a45" : "#46c86e"   // Tankobon's done tick, darker on a light scheme
    implicitWidth: 1100
    implicitHeight: 640

    // Spotlight's bar is this panel's search box.
    readonly property string barHint: "Search Tankobon, or filter: tv, movie, completed, airing…"
    readonly property var guideKeys: [
        { keys: ["↑", "↓"], text: "Move" }, { keys: ["Tab"], text: "List ⇄ the show" },
        { keys: ["←", "→"], text: "Tabs · seasons · chapters" }, { keys: ["Enter"], text: "Play, read, or open" },
        { keys: ["Ctrl", "Enter"], text: "The show's page in Tankobon" }, { keys: ["Ctrl", "1…5"], text: "Tabs" },
        { keys: ["Ctrl", "O"], text: "Open the folder on disk" }, { keys: ["Ctrl", "G"], text: "Get… (Tankobon's Get sheet)" },
        { keys: ["Ctrl", "M"], text: "MyAnimeList" }, { keys: ["Esc"], text: "Back" }
    ]

    // ---- state ----
    property string tab: "continue"
    property var tabAnswers: ({})           // tab → its parsed answers
    property var folderOf: ({})             // tab → the open library folder's id
    property var libItems: null             // anime + manga library items, for keyword filters
    property string query: ""
    property var searchRes: null
    property var malRes: null
    property string malKind: "anime"
    property var rows: []                   // the list now shown
    property int li: -1                     // its selected row
    property string col: "list"             // "list" or "show": where the keys go
    property var show: null                 // { kind, id, detailKind, title, … }
    property var details: ({})              // "dk:id" → detail item
    property var contentsOf: ({})           // "dk:id" → contents answer
    property var seasonOf: ({})             // "dk:id" → the picked season
    property var unfoldedOf: ({})           // "dk:id" → read volumes unfolded
    property int ti: -1                     // the selected episode or chapter cell
    property bool slide: false              // the list's highlight slides only when you move it, never on a rebuild
    property bool chose: false              // you picked a row since the last keystroke: rebuilds keep it
    property bool argShow: false            // opened on a show (arg): the list doesn't replace it until you move
    readonly property string showKey: show ? show.detailKind + ":" + show.id : ""
    readonly property bool anime: !!show && show.kind === "anime"
    readonly property var detail: showKey ? details[showKey] || null : null
    readonly property var contents: showKey ? contentsOf[showKey] || null : null
    readonly property var seasons: anime && contents ? P.seasonTabs(contents) : []
    readonly property string season: showKey ? seasonOf[showKey] || (contents ? P.defaultSeason(contents) : "") : ""
    readonly property var eps: anime && contents ? P.episodeRows(contents, season) : []
    readonly property var layout: !anime && contents ? P.mangaLayout(contents, !!unfoldedOf[showKey]) : ({ blocks: [], cells: [] })
    readonly property int bodyCount: anime ? eps.length : layout.cells.length
    readonly property var chips: show ? P.actions(show, detail || {}) : []
    readonly property var filter: P.keywords(query)
    readonly property bool filtering: !!query && filter.filters.length > 0 && ["mal", "commands"].indexOf(T.mode(query, true).mode) < 0
    property real now: Date.now() / 1000

    // ---- talking to tankobon-query ----
    function shq(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    // Several calls in one job: their answers in order, split by a marker line (an answer may span lines).
    readonly property string cutLine: "--8<-- tankobon --8<--"
    function multi(calls) { return ["sh", "-c", calls.map(cl => cl.map(shq).join(" ")).join("; echo; echo " + shq(cutLine) + "; ")] }
    function answers(out) { return String(out).split("\n" + cutLine + "\n").map(a => T.parse(a)) }
    function put(map, key, val) { const n = Object.assign({}, map); n[key] = val; return n }

    function rowsFor(t) { return P.listRows(t, tabAnswers[t] || [], now, folderOf[t]) }
    // Show `r` as the list, keeping the selection on `keepKey` when it's still there.
    function setRows(r, keepKey) {
        slide = false
        rows = r
        const k = keepKey ? r.findIndex(x => x.key === keepKey) : -1
        li = k >= 0 ? k : P.step(r, -1, 1)
        if (li >= 0 && !argShow) pick(r[li])
    }
    function loadTab(t) {
        if (t !== tab) { col = "list"; argShow = false }
        tab = t
        if (query) return
        setRows(rowsFor(t), "")
        listJob.request(t, multi(P.tabCalls(bin, t)))
    }
    function openFolder(id) {
        folderOf = put(folderOf, tab, id)
        setRows(rowsFor(tab), "")
    }
    function closeFolder() {
        const id = folderOf[tab]
        folderOf = put(folderOf, tab, null)
        setRows(rowsFor(tab), "folder:" + id)
    }
    readonly property bool inFolder: !query && folderOf[tab] !== undefined && folderOf[tab] !== null

    function pick(r) {
        if (!r || !r.selectable) return
        const s = r.show ? r.show : r.kind !== undefined && r.id !== undefined ? r : null
        if (!s) return
        if (show && show.kind === s.kind && show.id === s.id) return
        show = { kind: s.kind, id: s.id, detailKind: P.detailKind(s.kind), title: r.title, alt: r.alt || "", cover: r.cover || "" }
        ti = -1
        if (col === "show") col = "list"
        showWait.restart()
    }
    function loadShow() {
        if (!show) return
        const key = showKey
        if (details[key] === undefined) detailJob.request(key, [bin, "detail", show.detailKind, String(show.id)])
        if (contentsOf[key] === undefined) contentsJob.request(key, [bin, "contents", show.detailKind, String(show.id)])
    }

    // The bar.
    function barText(text) {
        query = text.trim()
        chose = false
        if (query) argShow = false
        malRes = null
        malWait.stop()
        if (!query) { searchRes = null; loadTab(tab); return }
        if (filtering) {
            if (!libItems) allJob.request("all", multi([[bin, "library", "anime", "--sort", "activity", "--limit", "1000"],
                                                       [bin, "library", "manga", "--sort", "activity", "--limit", "1000"]]))
            rebuildSearch()
            return
        }
        const q = T.mode(query, true)
        malKind = q.mode === "mal" ? q.kind : "anime"
        const words = q.mode === "mal" ? q.text : q.mode === "commands" ? q.text : query
        if (q.mode === "mal" || q.mode === "commands") searchRes = { v: 1, items: [], target: null }
        if (words && q.mode !== "mal" && q.mode !== "commands") searchJob.request(query, [bin, "search", query, "--limit", "12"])
        malWait.restart()
        rebuildSearch()
    }
    function rebuildSearch() {
        if (!query) return
        const keep = chose && li >= 0 && li < rows.length ? rows[li].key : ""
        if (filtering) { setRows(libItems ? P.filteredList(libItems, filter) : [], keep); return }
        const q = T.mode(query, true)
        // The first letter: wait for the library's answer instead of showing Commands alone, which then get pushed down.
        if (!searchRes && q.mode !== "mal" && q.mode !== "commands") return
        setRows(P.searchList(q.mode === "commands" || q.mode === "mal" ? q.text || query : query, searchRes, malRes, malKind), keep)
    }
    function barSubmit(text) { enter(false); return false }
    function barKey(e) {
        const ctrl = e.modifiers & Qt.ControlModifier
        const enterKey = e.key === Qt.Key_Return || e.key === Qt.Key_Enter
        const arrowsOurs = col === "show" || !query      // while typing, ←/→ move the bar's cursor
        if (enterKey) { enter(!!ctrl); return true }
        if (ctrl && e.key >= Qt.Key_1 && e.key <= Qt.Key_5) { loadTab(P.TABS[e.key - Qt.Key_1].id); return true }
        if (ctrl && e.key === Qt.Key_O) { chip("folder0") || chip("server-folder"); return true }
        if (ctrl && e.key === Qt.Key_G) { chip("get"); return true }
        if (ctrl && e.key === Qt.Key_M) { chip("mal"); return true }
        if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) { switchCol(); return true }
        if (e.key === Qt.Key_Down || e.key === Qt.Key_Up) { move(e.key === Qt.Key_Down ? 1 : -1); return true }
        if (e.key === Qt.Key_Right && arrowsOurs) { arrowRight(); return true }
        if (e.key === Qt.Key_Left && arrowsOurs) { arrowLeft(); return true }
        if (e.key === Qt.Key_Escape && col === "show") { col = "list"; return true }
        if (e.key === Qt.Key_Escape && inFolder) { closeFolder(); return true }
        if (e.key === Qt.Key_Backspace && inFolder && col === "list") { closeFolder(); return true }
        return false
    }
    Keys.onPressed: e => { if (barKey(e)) e.accepted = true }

    function bodyStart() { return anime ? P.episodeStart(eps) : P.gridStart(layout) }
    function toShow() {
        if (!bodyCount) return false
        col = "show"
        if (ti < 0 || ti >= bodyCount) ti = bodyStart()
        return true
    }
    function switchCol() { if (col === "list") toShow(); else col = "list" }
    function move(d) {
        argShow = false
        if (col === "list") { slide = true; chose = true }
        if (col === "list") { const j = P.step(rows, li, d); if (j >= 0) { li = j; pick(rows[j]) } return }
        if (anime) ti = Math.max(0, Math.min(eps.length - 1, ti + d))
        else ti = P.gridMove(layout, ti, d > 0 ? "down" : "up")
    }
    function setSeason(key) {
        if (!showKey || key === season) return
        seasonOf = put(seasonOf, showKey, key)
        ti = P.episodeStart(P.episodeRows(contents, key))
    }
    function stepSeason(d) {
        const i = seasons.findIndex(s => s.key === season)
        const j = i + d
        if (j < 0 || j >= seasons.length) return false
        setSeason(seasons[j].key)
        return true
    }
    // ←/→ in the list switch the tabs (wrapping); while typing they never get here (the bar's cursor has them).
    function stepTab(d) {
        if (query) return
        const n = P.TABS.length
        loadTab(P.TABS[(P.TABS.findIndex(t => t.id === tab) + d + n) % n].id)
    }
    function arrowRight() {
        if (col === "list") { stepTab(1); return }
        if (anime) stepSeason(1)
        else ti = P.gridMove(layout, ti, "right")
    }
    function arrowLeft() {
        if (col === "list") { stepTab(-1); return }
        if (anime) { if (!stepSeason(-1)) col = "list"; return }
        const j = P.gridMove(layout, ti, "left")
        if (j < 0) col = "list"
        else ti = j
    }
    function unfold() {
        unfoldedOf = put(unfoldedOf, showKey, true)
        ti = 0
    }
    function enter(ctrl) {
        if (col === "show") {
            if (ctrl && show) { go(P.pageRoute(show)); return }
            if (anime) { const e = eps[ti]; if (e && e.route) go(e.route); return }
            const cell = layout.cells[ti]
            if (!cell) return
            if (cell.folded) unfold()
            else if (cell.route) go(cell.route)
            return
        }
        const r = rows[li]
        if (!r || !r.selectable) return
        if (r.folder) { openFolder(r.folder.id); return }
        if (r.url && ctrl) { api.openUrl(r.url); api.close(); return }
        if (r.route && !(r.kind !== undefined && r.id !== undefined)) { go(r.route); return }
        if (ctrl) { go(P.pageRoute(r)); return }
        if (!toShow() && r.next) go(r.next)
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
        if (a && a.kind) { pick({ kind: a.kind, id: a.id, title: "", selectable: true }); argShow = true }
        loadTab(tab)
    }

    Timer { id: showWait; interval: 90; onTriggered: face.loadShow() }
    Timer {
        id: malWait
        interval: 300
        onTriggered: {
            const q = T.mode(face.query, true)
            if (!face.query || q.mode === "commands" || face.filtering) return
            if (q.mode === "mal" ? q.text : P.wantsMal(face.query, face.searchRes))
                malJob.request(face.query, [face.bin, "mal", face.malKind, q.mode === "mal" ? q.text : face.query, "--limit", "6"])
        }
    }
    Timer { interval: 60000; running: true; repeat: true; onTriggered: face.now = Date.now() / 1000 }

    LatestJob {
        id: listJob; limit: 5
        onResult: (t, out) => {
            face.tabAnswers = face.put(face.tabAnswers, t, face.answers(out))
            if (t !== face.tab || face.query) return
            face.setRows(face.rowsFor(t), face.li >= 0 && face.rows[face.li] ? face.rows[face.li].key : "")
        }
    }
    LatestJob {
        id: allJob; limit: 8
        onResult: (t, out) => {
            const a = face.answers(out)
            face.libItems = a.filter(x => x && !x.error).reduce((all, x) => all.concat(Array.isArray(x.items) ? x.items : []), [])
            face.rebuildSearch()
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
        onResult: (key, out) => face.contentsOf = face.put(face.contentsOf, key, T.parse(out))
    }

    // ---- small pieces ----

    // Tankobon's text tabs: plain words, the picked one bold, full colour, lifted a little.
    component TextTab: Item {
        id: tt
        property string text: ""
        property bool on: false
        property bool dim: false            // a finished season
        property int size: 14
        signal clicked()
        width: tl.implicitWidth; height: tl.implicitHeight + 6
        Text {
            id: tl
            y: tt.on ? 0 : 3
            text: tt.text
            font.family: face.font; font.pixelSize: Math.round(tt.size * face.k)
            font.weight: tt.on ? Font.Bold : Font.Normal
            color: tt.on ? face.c.on_surface : tm.containsMouse ? face.c.on_surface : face.c.on_surface_variant
            opacity: tt.dim && !tt.on ? 0.55 : 1
            Behavior on y { NumberAnimation { duration: 144; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 144 } }
        }
        MouseArea { id: tm; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; onClicked: tt.clicked() }
    }

    // An image that crossfades to its next source instead of blinking out: the old one stays until the new is ready.
    component Fade: Item {
        id: fd
        property string src: ""
        property real level: 1
        property int fill: Image.PreserveAspectCrop
        property int sizeW: 600
        property var cur: null
        readonly property bool ready: !!cur && cur.status === Image.Ready && cur.opacity > 0
        onSrcChanged: load()
        onLevelChanged: if (cur && cur.status === Image.Ready) cur.opacity = level
        Component.onCompleted: load()
        function load() {
            if (cur && String(cur.source) === src) return
            const nxt = cur === ia ? ib : ia
            nxt.source = src
            if (!src) { if (cur) cur.opacity = 0; cur = nxt; return }
            if (nxt.status === Image.Ready) reveal(nxt)
        }
        function reveal(img) {
            if (String(img.source) !== src) return
            const old = cur
            cur = img
            img.opacity = level
            if (old && old !== img) old.opacity = 0
        }
        Image {
            id: ia
            anchors.fill: parent; fillMode: fd.fill; asynchronous: true; sourceSize.width: fd.sizeW; opacity: 0
            onStatusChanged: if (status === Image.Ready) fd.reveal(ia)
            Behavior on opacity { NumberAnimation { duration: 306; easing.type: Easing.InOutQuad } }
        }
        Image {
            id: ib
            anchors.fill: parent; fillMode: fd.fill; asynchronous: true; sourceSize.width: fd.sizeW; opacity: 0
            onStatusChanged: if (status === Image.Ready) fd.reveal(ib)
            Behavior on opacity { NumberAnimation { duration: 306; easing.type: Easing.InOutQuad } }
        }
    }

    // A cover that fades in once loaded (scrolling the list doesn't pop).
    component Cover: ClippingRectangle {
        id: cv
        property string path: ""
        property int sizeW: 60
        radius: 4
        color: Qt.alpha(face.c.on_surface, 0.06)
        Image {
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: cv.sizeW
            source: P.fileUrl(cv.path)
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
        }
    }

    // Tankobon's done tick: a green disc with a check.
    component Tick: Rectangle {
        property int s: 16
        width: s; height: s; radius: s / 2
        color: face.green
        Text {
            anchors.centerIn: parent
            text: "✓"
            font.pixelSize: Math.round(parent.s * 0.7); font.weight: Font.Bold
            color: "#0b1a10"
        }
    }

    // ---- the left column: tabs and the list ----
    Item {
        id: left
        x: 0; y: 0; width: 380; height: parent.height

        Row {
            id: tabsRow
            x: 20; y: 14; spacing: 13
            visible: !face.query
            Repeater {
                model: P.TABS
                TextTab {
                    required property var modelData
                    text: modelData.title
                    on: face.tab === modelData.id
                    onClicked: face.loadTab(modelData.id)
                }
            }
        }
        Text {
            x: 20; y: 17
            visible: !!face.query
            text: face.filtering ? "Filtered" : "Results"
            font.family: face.font; font.pixelSize: Math.round(14 * face.k); font.weight: Font.Bold
            color: face.c.on_surface
        }

        ListView {
            id: list
            x: 8; y: 50; width: parent.width - 16; height: parent.height - y - 8
            clip: true
            model: face.rows
            currentIndex: face.li
            // ListView moves its own currentIndex when the model changes; keep it on li.
            Connections { target: face; function onLiChanged() { list.currentIndex = face.li } }
            onCountChanged: currentIndex = face.li
            onModelChanged: currentIndex = face.li
            boundsBehavior: Flickable.StopAtBounds
            // The selection slides and the list scrolls smoothly to keep it in view.
            highlightFollowsCurrentItem: true
            highlightMoveDuration: face.slide ? 160 : 0
            highlightResizeDuration: 0
            highlightRangeMode: ListView.ApplyRange
            preferredHighlightBegin: 52
            preferredHighlightEnd: height - 52
            highlight: Rectangle {
                radius: 10
                visible: face.li >= 0
                color: Qt.alpha(face.c.primary, face.col === "list" ? 0.22 : 0.09)
                Behavior on color { ColorAnimation { duration: 144 } }
            }
            delegate: Item {
                id: lr
                required property var modelData
                required property int index
                readonly property bool fold: !!modelData.folder
                width: list.width
                height: modelData.header ? (modelData.back ? 40 : 30) : 52
                // section headers (and the filter names)
                Text {
                    visible: !!lr.modelData.header && !lr.modelData.back
                    x: 12; anchors.bottom: parent.bottom; anchors.bottomMargin: 6
                    text: lr.modelData.title || ""
                    font.family: face.font; font.pixelSize: Math.round(11 * face.k); font.weight: Font.DemiBold
                    font.capitalization: Font.AllUppercase; font.letterSpacing: 0.6
                    color: face.c.on_surface_variant
                }
                // the open folder: ‹ Name, back out of it
                Text {
                    visible: !!lr.modelData.back
                    x: 12; anchors.verticalCenter: parent.verticalCenter
                    text: "‹  " + (lr.modelData.title || "")
                    font.family: face.font; font.pixelSize: Math.round(15 * face.k); font.weight: Font.Bold
                    color: bm.containsMouse ? face.c.primary : face.c.on_surface
                    MouseArea { id: bm; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; onClicked: face.closeFolder() }
                }
                Item {
                    visible: !lr.modelData.header
                    anchors.fill: parent; anchors.margins: 2
                    Rectangle {
                        anchors.fill: parent; radius: 10
                        color: lm.containsMouse && lr.index !== face.li ? Qt.alpha(face.c.on_surface, 0.05) : "transparent"
                    }
                    // a folder: Tankobon's 2×2 mosaic of its covers
                    Rectangle {
                        visible: lr.fold
                        x: 8; anchors.verticalCenter: parent.verticalCenter
                        width: 42; height: 42; radius: 6
                        color: Qt.alpha(face.c.on_surface, 0.08)
                        Grid {
                            anchors.centerIn: parent
                            columns: 2; spacing: 2
                            Repeater {
                                model: lr.fold ? 4 : 0
                                Cover {
                                    required property int index
                                    width: 18; height: 18; radius: 3
                                    path: (lr.modelData.covers || [])[index] || ""
                                }
                            }
                        }
                    }
                    // a show: its cover, faded with a green tick once it's done
                    Cover {
                        visible: !lr.fold
                        x: 8 + 6; anchors.verticalCenter: parent.verticalCenter
                        width: 30; height: 42
                        path: lr.modelData.cover || ""
                        opacity: lr.modelData.done ? 0.45 : 1
                    }
                    Tick {
                        visible: !!lr.modelData.done
                        s: 14
                        x: 8 + 6 + 30 - 9; y: parent.height / 2 + 21 - 10
                    }
                    Column {
                        x: 60; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - (lr.fold ? 30 : 10)
                        spacing: 2
                        opacity: lr.modelData.done ? 0.5 : 1
                        Text {
                            width: parent.width; elide: Text.ElideRight
                            text: lr.modelData.title || ""
                            font.family: face.font; font.pixelSize: Math.round(14 * face.k)
                            font.weight: lr.fold ? Font.DemiBold : Font.Normal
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
                    Text {
                        visible: lr.fold
                        anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
                        text: "›"
                        font.family: face.font; font.pixelSize: Math.round(18 * face.k)
                        color: face.c.on_surface_variant
                    }
                }
                MouseArea {
                    id: lm
                    anchors.fill: parent; hoverEnabled: true
                    enabled: !lr.modelData.header
                    onClicked: {
                        face.col = "list"; face.li = lr.index; face.chose = true
                        if (lr.fold) face.openFolder(lr.modelData.folder.id)
                        else face.pick(lr.modelData)
                    }
                    onDoubleClicked: { face.li = lr.index; face.enter(false) }
                }
            }
            Text {
                anchors.centerIn: parent
                visible: face.rows.length === 0 || (face.rows.length === 1 && !!face.rows[0].header)
                width: parent.width - 40
                horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                text: face.filtering ? (face.libItems ? "Nothing matches" : "Loading…")
                    : face.query ? "Nothing found" : face.inFolder ? "This folder is empty"
                    : face.tab === "calendar" ? "Nothing airing this week" : "Loading…"
                font.family: face.font; font.pixelSize: Math.round(13 * face.k)
                color: face.c.on_surface_variant
            }
        }
    }
    Rectangle { x: left.width; y: 0; width: 1; height: parent.height; color: Qt.alpha(face.c.outline_variant || face.c.on_surface, 0.25) }

    // ---- the right column: hero, actions, then seasons + episodes or the volumes ----
    Item {
        id: right
        x: left.width + 1; y: 0; width: parent.width - x; height: parent.height
        clip: true
        visible: !!face.show

        Item {
            id: hero
            width: parent.width; height: 226
            Fade {
                anchors.fill: parent
                sizeW: 1400
                src: P.heroArt(face.detail && !face.detail.error ? face.detail : face.show ? { cover: face.show.cover } : null)
                level: face.detail && (face.detail.backdrop || face.detail.banner) ? 0.7 : 0.28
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
                width: 108; height: 154; radius: 8
                color: Qt.alpha(face.c.on_surface, 0.06)
                Fade {
                    anchors.fill: parent
                    sizeW: 240
                    src: {
                        const d = face.detail && !face.detail.error ? face.detail : null
                        return P.fileUrl(d && (d.coverLarge || d.cover) || (face.show ? face.show.cover : ""))
                    }
                }
            }
            Column {
                id: heroText
                x: cover.x + cover.width + 18
                y: hero.height - height - 16
                width: hero.width - x - 22
                spacing: 4
                Text {
                    width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                    text: face.detail && face.detail.title ? face.detail.title : face.show ? face.show.title : ""
                    font.family: face.font; font.pixelSize: Math.round(24 * face.k); font.weight: Font.Bold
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
                // Actions: the first (Play/Read) is Tankobon's one solid button, the rest are text buttons.
                Flow {
                    width: parent.width; spacing: 18
                    topPadding: 8
                    Repeater {
                        model: face.chips
                        Item {
                            id: ch
                            required property var modelData
                            required property int index
                            readonly property bool primary: index === 0 && modelData.id === "next"
                            width: primary ? cl.implicitWidth + 28 : cl.implicitWidth
                            height: 30
                            Rectangle {
                                anchors.fill: parent; radius: 15
                                visible: ch.primary
                                color: cm.containsMouse ? Qt.alpha(face.c.on_surface, 0.88) : face.c.on_surface
                            }
                            Text {
                                id: cl
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: !ch.primary && cm.containsMouse ? -1 : 0
                                text: ch.modelData.title
                                font.family: face.font; font.pixelSize: Math.round(13 * face.k); font.weight: Font.DemiBold
                                color: ch.primary ? face.c.surface : cm.containsMouse ? face.c.on_surface : face.c.on_surface_variant
                                Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 108 } }
                            }
                            MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: face.doChip(ch.modelData) }
                        }
                    }
                }
            }
            // A new show's text eases in instead of snapping.
            NumberAnimation { id: heroIn; target: heroText; property: "opacity"; from: 0.2; to: 1; duration: 234; easing.type: Easing.OutQuad }
            Connections { target: face; function onShowKeyChanged() { heroIn.restart() } }
        }

        Text {
            id: synopsis
            x: 22; y: hero.height + 4; width: parent.width - 44
            visible: text !== ""
            text: face.detail && face.detail.synopsis ? face.detail.synopsis.replace(/\s+/g, " ") : ""
            wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
            font.family: face.font; font.pixelSize: Math.round(12 * face.k); lineHeight: 1.1
            color: face.c.on_surface_variant
        }
        readonly property real bodyY: (synopsis.visible ? synopsis.y + synopsis.height : hero.height) + 12

        // -- anime: the seasons bar and the episodes --
        Row {
            id: seasonBar
            x: 22; y: right.bodyY
            spacing: 20
            visible: face.anime && face.seasons.length > 0
            Repeater {
                model: face.anime ? face.seasons : []
                TextTab {
                    required property var modelData
                    text: modelData.label
                    on: modelData.key === face.season
                    dim: modelData.done
                    onClicked: face.setSeason(modelData.key)
                }
            }
        }
        ListView {
            id: epView
            visible: face.anime
            x: 12; y: seasonBar.visible ? seasonBar.y + seasonBar.height + 8 : right.bodyY
            width: parent.width - 24; height: parent.height - y - 8
            clip: true
            model: face.eps
            currentIndex: face.ti
            // ListView moves its own currentIndex when the model changes; keep it on ti.
            Connections { target: face; function onTiChanged() { epView.currentIndex = face.ti } }
            onCountChanged: currentIndex = face.ti
            boundsBehavior: Flickable.StopAtBounds
            highlightFollowsCurrentItem: true
            highlightMoveDuration: 160
            highlightResizeDuration: 0
            highlightRangeMode: ListView.ApplyRange
            preferredHighlightBegin: 40
            preferredHighlightEnd: height - 40
            highlight: Rectangle { radius: 10; color: Qt.alpha(face.c.primary, 0.22); visible: face.col === "show" }
            delegate: Item {
                id: er
                required property var modelData
                required property int index
                width: epView.width; height: 84
                Rectangle {
                    anchors.fill: parent; anchors.margins: 2; radius: 10
                    color: erm.containsMouse && !(face.col === "show" && face.ti === er.index) ? Qt.alpha(face.c.on_surface, 0.05) : "transparent"
                }
                // the episode's frame (16:9), a progress line on the one you're in
                ClippingRectangle {
                    id: thumb
                    x: 10; anchors.verticalCenter: parent.verticalCenter
                    width: 128; height: 72; radius: 6
                    color: Qt.alpha(face.c.on_surface, 0.07)
                    opacity: er.modelData.done ? 0.45 : er.modelData.missing ? 0.35 : 1
                    Text {
                        anchors.centerIn: parent
                        visible: thImg.status !== Image.Ready
                        text: er.modelData.label.replace(/^Episode /, "")
                        font.family: face.font; font.pixelSize: Math.round(18 * face.k); font.weight: Font.Bold
                        color: Qt.alpha(face.c.on_surface_variant, 0.6)
                    }
                    Image {
                        id: thImg
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: 256
                        source: P.fileUrl(er.modelData.thumb)
                        opacity: status === Image.Ready ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 180 } }
                    }
                    Rectangle {
                        visible: er.modelData.current
                        anchors.bottom: parent.bottom
                        height: 3; color: face.c.primary
                        width: parent.width * Math.max(0.05, er.modelData.progress)
                    }
                }
                Tick { visible: er.modelData.done; s: 18; x: thumb.x + thumb.width - 22; y: thumb.y + 4 }
                Column {
                    x: thumb.x + thumb.width + 16; anchors.verticalCenter: parent.verticalCenter
                    width: note.x - x - 12
                    spacing: 3
                    opacity: er.modelData.done ? 0.5 : er.modelData.missing ? 0.45 : 1
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: (er.modelData.current ? "▶  " : "") + er.modelData.label
                        font.family: face.font; font.pixelSize: Math.round(14 * face.k); font.weight: Font.DemiBold
                        color: er.modelData.current ? face.c.primary : face.c.on_surface
                    }
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        visible: text !== ""
                        text: er.modelData.title
                        font.family: face.font; font.pixelSize: Math.round(13 * face.k)
                        color: face.c.on_surface_variant
                    }
                }
                Text {
                    id: note
                    anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
                    text: er.modelData.note
                    font.family: face.font; font.pixelSize: Math.round(12 * face.k)
                    color: face.c.on_surface_variant
                    opacity: er.modelData.done ? 0.6 : 1
                }
                MouseArea {
                    id: erm
                    anchors.fill: parent; hoverEnabled: true
                    onClicked: { face.col = "show"; face.ti = er.index }
                    onDoubleClicked: { face.col = "show"; face.ti = er.index; face.enter(false) }
                }
            }
        }

        // -- manga: Tankobon's volume page --
        Flickable {
            id: volView
            visible: !face.anime
            x: 12; y: right.bodyY
            width: parent.width - 24; height: parent.height - y - 8
            clip: true
            contentHeight: blocks.height
            boundsBehavior: Flickable.StopAtBounds
            Behavior on contentY { id: volScroll; NumberAnimation { duration: 162; easing.type: Easing.OutCubic } }
            // Keep the selected chapter in view.
            function reveal(y0, h) {
                const top = y0 - 12, bottom = y0 + h + 12
                if (top < contentY) contentY = Math.max(0, top)
                else if (bottom > contentY + height) contentY = Math.min(Math.max(0, contentHeight - height), bottom - height)
            }
            Connections {
                target: face
                function onTiChanged() { if (!face.anime && face.col === "show") Qt.callLater(volView.revealSel) }
                function onShowKeyChanged() { volScroll.enabled = false; volView.contentY = 0; volScroll.enabled = true }
            }
            function revealSel() {
                const cell = face.layout.cells[face.ti]
                if (!cell) return
                const b = blocksRep.itemAt(cell.block)
                if (b) reveal(b.y + b.cellY(cell.row), b.cellH)
            }

            Column {
                id: blocks
                width: volView.width
                spacing: 10
                Repeater {
                    id: blocksRep
                    model: face.layout.blocks
                    Item {
                        id: blk
                        required property var modelData
                        required property int index
                        readonly property bool folded: modelData.type === "folded"
                        readonly property int nRows: folded ? 1 : Math.ceil(modelData.cells.length / 3)
                        readonly property int cellH: 32
                        readonly property int headH: 50
                        function cellY(row) { return folded ? 0 : headH + row * cellH }
                        width: blocks.width
                        height: folded ? 62 : Math.max(modelData.cover ? 140 : 0, headH + nRows * cellH + 6)
                        readonly property bool selHere: face.col === "show" && face.layout.cells[face.ti] !== undefined
                                                        && face.layout.cells[face.ti].block === index

                        // folded: "Volumes 1–14 ✓", their covers in a strip, "14 volumes read · 122 chapters"
                        Rectangle {
                            visible: blk.folded
                            anchors.fill: parent; radius: 10
                            color: blk.selHere ? Qt.alpha(face.c.primary, 0.22) : fm.containsMouse ? Qt.alpha(face.c.on_surface, 0.05) : "transparent"
                            Row {
                                id: strip
                                x: 10; anchors.verticalCenter: parent.verticalCenter
                                spacing: 3
                                Repeater {
                                    model: blk.folded ? blk.modelData.covers.slice(0, 8) : []
                                    Cover { required property var modelData; width: 32; height: 46; radius: 3; path: modelData }
                                }
                            }
                            Column {
                                x: strip.x + strip.width + 16; anchors.verticalCenter: parent.verticalCenter
                                spacing: 3
                                Row {
                                    spacing: 8
                                    Text {
                                        text: blk.modelData.label
                                        font.family: face.font; font.pixelSize: Math.round(14 * face.k); font.weight: Font.DemiBold
                                        color: face.c.on_surface
                                    }
                                    Tick { s: 15; anchors.verticalCenter: parent.verticalCenter }
                                }
                                Text {
                                    text: blk.modelData.note
                                    font.family: face.font; font.pixelSize: Math.round(12 * face.k)
                                    color: face.c.on_surface_variant
                                }
                            }
                            Text {
                                anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
                                text: "Show"
                                font.family: face.font; font.pixelSize: Math.round(12 * face.k)
                                color: fm.containsMouse ? face.c.on_surface : face.c.on_surface_variant
                            }
                            MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; onClicked: face.unfold() }
                        }

                        // a volume: its cover, "Volume 15", "Chapters 123–133 · 8 of 11 read", chapters in 3 columns
                        Cover {
                            id: vcov
                            visible: !blk.folded && !!blk.modelData.cover
                            x: 6; y: 4
                            width: 92; height: 132; radius: 6
                            sizeW: 200
                            path: blk.modelData.cover || ""
                            opacity: blk.modelData.done ? 0.5 : 1
                        }
                        Tick { visible: !blk.folded && !!blk.modelData.done && vcov.visible; s: 18; x: vcov.x + vcov.width - 22; y: vcov.y + 4 }
                        Item {
                            id: vbody
                            visible: !blk.folded
                            x: vcov.visible ? vcov.x + vcov.width + 18 : 6
                            width: blk.width - x - 4; height: blk.height
                            Text {
                                y: 4
                                text: blk.modelData.label
                                font.family: face.font; font.pixelSize: Math.round(16 * face.k); font.weight: Font.Bold
                                color: face.c.on_surface
                            }
                            Text {
                                y: 26
                                text: blk.modelData.note
                                font.family: face.font; font.pixelSize: Math.round(12 * face.k)
                                color: face.c.on_surface_variant
                            }
                            Repeater {
                                model: blk.folded ? [] : blk.modelData.cells
                                Rectangle {
                                    id: cc
                                    required property var modelData     // an index into face.layout.cells
                                    readonly property var cell: face.layout.cells[modelData]
                                    readonly property bool sel: face.col === "show" && face.ti === modelData
                                    readonly property real colW: (vbody.width - 2 * 12) / 3
                                    x: cell.col * (colW + 12); y: blk.headH + cell.row * blk.cellH
                                    width: colW; height: blk.cellH - 2
                                    radius: 7
                                    color: sel ? Qt.alpha(face.c.primary, 0.22) : ccm.containsMouse ? Qt.alpha(face.c.on_surface, 0.05) : "transparent"
                                    Behavior on color { ColorAnimation { duration: 108 } }
                                    Text {
                                        id: cl2
                                        x: 8; anchors.verticalCenter: parent.verticalCenter
                                        width: cn.x - x - 8; elide: Text.ElideRight
                                        text: cc.cell.label + (cc.cell.title ? "  " + cc.cell.title : "")
                                        font.family: face.font; font.pixelSize: Math.round(13 * face.k)
                                        font.weight: cc.cell.state === "in_progress" ? Font.DemiBold : Font.Normal
                                        color: cc.cell.done ? face.c.on_surface_variant : face.c.on_surface
                                        opacity: cc.cell.done ? 0.7 : cc.cell.missing ? 0.45 : 1
                                    }
                                    Rectangle {   // Tankobon's underline under the chapter you're in
                                        visible: cc.cell.state === "in_progress"
                                        x: cl2.x; y: parent.height - 3
                                        width: Math.min(cl2.implicitWidth, cl2.width); height: 2; radius: 1
                                        color: face.c.on_surface
                                    }
                                    Row {
                                        id: cn
                                        anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                                        spacing: 5
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: cc.cell.note
                                            font.family: face.font; font.pixelSize: Math.round(11 * face.k)
                                            color: face.c.on_surface_variant
                                            opacity: cc.cell.done ? 0.7 : 1
                                        }
                                        Text {
                                            visible: cc.cell.done
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "✓"
                                            font.pixelSize: Math.round(13 * face.k); font.weight: Font.Bold
                                            color: face.green
                                        }
                                    }
                                    MouseArea {
                                        id: ccm
                                        anchors.fill: parent; hoverEnabled: true
                                        onClicked: { face.col = "show"; face.ti = cc.modelData }
                                        onDoubleClicked: { face.col = "show"; face.ti = cc.modelData; face.enter(false) }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Text {
            x: 22; y: right.bodyY + 30; width: parent.width - 44
            visible: face.bodyCount === 0
            horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
            text: !face.contents ? "Loading…"
                : face.contents.error && face.contents.error.kind === "usage" ? "This Tankobon can't list episodes yet (needs M209)"
                : face.contents.error ? (face.contents.error.message || "Tankobon couldn't answer") : "Nothing here yet"
            font.family: face.font; font.pixelSize: Math.round(13 * face.k)
            color: face.c.on_surface_variant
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
