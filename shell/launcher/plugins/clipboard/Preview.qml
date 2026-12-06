// Clipboard entry preview: the full text (first 20 000 chars) or the image, decoded with cliphist.
import QtQuick
import "../../core"
import "../../lib/clip.js" as Clip

Item {
    id: pv
    property var entry: null
    property var api: null
    readonly property var c: api ? api.colors : ({})
    readonly property var e: entry && entry.entry ? entry.entry : null
    readonly property string line: e ? e.line : ""
    readonly property int cap: 20000
    property string body: ""
    property string image: ""

    onLineChanged: {
        body = ""; image = ""
        if (!e || !api) return
        if (e.isImage) {
            const path = Clip.cachePath(api.home, e)
            // decode once; drop cached images older than a week
            job.request(line, ["sh", "-c", 'd=$(dirname "$2"); mkdir -p "$d"; find "$d" -type f -mtime +7 -delete 2>/dev/null; ' +
                               '[ -s "$2" ] || printf "%s" "$1" | cliphist decode > "$2"; printf "%s" "$2"', "sh", line, path])
        } else {
            job.request(line, ["sh", "-c", 'printf "%s" "$1" | cliphist decode | head -c "$2"', "sh", line, String(cap + 1)])
        }
    }
    LatestJob {
        id: job
        onResult: (l, out) => {
            if (l !== pv.line || !pv.e) return
            if (pv.e.isImage) pv.image = out ? "file://" + out.split("/").map(encodeURIComponent).join("/") : ""
            else pv.body = out
        }
    }

    Column {
        anchors.fill: parent
        spacing: 12
        Image {
            width: parent.width
            height: visible ? Math.min(300, parent.height - 60) : 0
            visible: !!(pv.e && pv.e.isImage)
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            cache: false
            sourceSize.width: 760
            source: pv.image
        }
        Rectangle {
            width: parent.width
            height: visible ? parent.height - 40 : 0
            visible: !!(pv.e && !pv.e.isImage)
            radius: 10
            color: Qt.alpha(pv.c.surface_container_high, 0.7)
            clip: true
            Flickable {
                id: fl
                anchors { fill: parent; margins: 10 }
                contentHeight: txt.paintedHeight
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                Text {
                    id: txt
                    width: fl.width
                    text: pv.body.length > pv.cap ? pv.body.slice(0, pv.cap) + "\n…" : pv.body
                    textFormat: Text.PlainText
                    font.family: pv.api ? pv.api.monoFont : ""
                    font.pixelSize: 11
                    color: pv.c.on_surface_variant
                    wrapMode: Text.WrapAnywhere
                }
            }
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: !pv.e ? "" : pv.e.isImage ? pv.entry.subtitle
                : (pv.body.length > pv.cap ? "over " + pv.cap + " chars" : Clip.stats(pv.body))
            font.family: pv.api ? pv.api.font : ""
            font.pixelSize: 12
            color: pv.c.on_surface_variant
            opacity: 0.8
        }
    }
}
