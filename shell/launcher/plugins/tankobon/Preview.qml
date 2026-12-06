// Preview of a Tankobon row. A library show: cover, names, progress, what's next, MyAnimeList score and status,
// airing countdown, genres and the synopsis (from `tankobon-query detail`, fetched once per show by the provider).
// A MyAnimeList result: its picture, type, year and score. A command or error row: its glyph and title.
import QtQuick

Item {
    id: pv
    property var entry: null
    property var api: null
    readonly property var c: api ? api.colors : ({})
    readonly property var tk: api ? api.provider("tankobon") : null
    readonly property bool isShow: !!(entry && entry.kind && entry.itemId !== undefined)
    readonly property bool isMal: !!(entry && entry.malId)
    readonly property var d: isShow && tk ? (tk.details[detailKind + ":" + entry.itemId] || null) : null
    readonly property string detailKind: entry && entry.kind === "anime" ? "anime" : "series"
    readonly property var info: d && !d.error ? d : null
    // Checks entry itself: onEntryChanged can run before isShow has caught up with a null entry.
    function fetch() { if (entry && entry.kind && entry.itemId !== undefined && tk) tk.detail(detailKind, entry.itemId) }
    onEntryChanged: fetch()
    Component.onCompleted: fetch()

    function cover() {
        if (info && info.coverLarge) return "file://" + info.coverLarge
        if (entry && entry.icon && entry.icon.charAt(0) === "/") return "file://" + entry.icon
        if (isMal && entry.picture) return entry.picture.charAt(0) === "/" ? "file://" + entry.picture : entry.picture
        return ""
    }
    function lines() {
        const out = []
        if (!entry) return out
        if (info) {
            if (info.progress && info.progress.total)
                out.push((entry.kind === "anime" ? "Watched " : "Read ") + info.progress.done + " / " + info.progress.total)
            if (info.next && info.next.label) out.push("Next: " + info.next.label)
            const mal = []
            if (typeof info.score === "number") mal.push("MAL ★ " + info.score.toFixed(2))
            if (info.myStatus) mal.push(String(info.myStatus).replace(/_/g, " "))
            if (typeof info.myScore === "number" && info.myScore > 0) mal.push("your score " + info.myScore)
            if (mal.length) out.push(mal.join(" · "))
            if (info.airing && info.airing.at)
                out.push((info.airing.episode ? "E" + info.airing.episode : "Next episode") + " airs " + when(info.airing.at))
            if (info.onServer) out.push("On server")
            if (Array.isArray(info.genres) && info.genres.length) out.push(info.genres.slice(0, 5).join(", "))
        } else if (entry.subtitle) out.push(entry.subtitle)
        return out
    }
    function when(at) {
        const s = at - Date.now() / 1000
        if (s <= 0) return "now"
        const h = Math.floor(s / 3600), dd = Math.floor(h / 24)
        return dd >= 1 ? "in " + dd + (dd === 1 ? " day" : " days") : h >= 1 ? "in " + h + " h" : "in " + Math.max(1, Math.round(s / 60)) + " min"
    }

    Flickable {
        anchors.fill: parent
        contentHeight: col.height
        clip: true
        interactive: contentHeight > height
        Column {
            id: col
            width: parent.width
            spacing: 10

            Item {
                width: parent.width
                height: art.visible ? Math.min(art.paintedHeight || 220, 260) : glyph.height
                Image {
                    id: art
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width, 180); height: 260
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true          // file:// and https only, never image://icon
                    source: pv.cover()
                    sourceSize.width: 360
                    visible: status === Image.Ready
                }
                Text {
                    id: glyph
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: !art.visible
                    text: pv.entry && pv.entry.glyph ? pv.entry.glyph : String.fromCodePoint(0xF0FCE)
                    font.family: pv.api ? pv.api.monoFont : ""
                    font.pixelSize: 64
                    color: pv.c.on_surface_variant
                }
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: pv.info && pv.info.title ? pv.info.title : pv.entry ? pv.entry.title : ""
                font.family: pv.api ? pv.api.font : ""
                font.pixelSize: 18
                font.weight: Font.DemiBold
                color: pv.c.on_surface
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                visible: text !== ""
                text: pv.info && pv.info.subtitle ? pv.info.subtitle : pv.entry && pv.entry.alt ? pv.entry.alt : ""
                font.family: pv.api ? pv.api.font : ""
                font.pixelSize: 13
                color: pv.c.on_surface_variant
            }
            Repeater {
                model: pv.lines()
                Text {
                    required property string modelData
                    width: col.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: modelData
                    font.family: pv.api ? pv.api.font : ""
                    font.pixelSize: 13
                    color: pv.c.on_surface
                }
            }
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                maximumLineCount: 6
                elide: Text.ElideRight
                visible: text !== ""
                text: pv.info && pv.info.synopsis ? pv.info.synopsis : ""
                font.family: pv.api ? pv.api.font : ""
                font.pixelSize: 12
                lineHeight: 1.15
                color: pv.c.on_surface_variant
            }
        }
    }
}
