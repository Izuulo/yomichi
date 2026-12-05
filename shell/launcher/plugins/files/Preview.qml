// File preview: image, the start of a text file, or the icon; plus size and modified date (stat).
import QtQuick
import "../../core"
import "../../lib/files.js" as Files

Item {
    id: pv
    property var entry: null
    property var api: null
    readonly property var c: api ? api.colors : ({})
    readonly property string path: entry && entry.path ? entry.path : ""
    property string kind: path ? (entry.isDir ? "folder" : Files.kindOf(entry.title)) : "other"
    property string info: ""
    property string snippet: ""

    onPathChanged: {
        info = ""; snippet = ""
        if (!path) return
        kind = entry.isDir ? "folder" : Files.kindOf(entry.title)
        statJob.request(path, ["stat", "-c", "%s|%Y|%F", "--", path])
        if (kind === "text") headJob.request(path, ["head", "-c", "3000", "--", path])
    }
    LatestJob {
        id: statJob
        onResult: (p, out) => {
            if (p !== pv.path) return
            const [size, mtime, type] = out.trim().split("|")
            if (type === "directory") pv.kind = "folder"
            const when = Number(mtime)
            const sizeText = type === "directory" ? "Folder" : (isFinite(Number(size)) && size ? Files.humanSize(Number(size)) : "")
            const dateText = isFinite(when) && mtime
                ? new Date(when * 1000).toLocaleString(Qt.locale(), "d MMM yyyy, HH:mm") : ""
            pv.info = [sizeText, dateText].filter(s => s).join(" · ")
        }
    }
    LatestJob { id: headJob; onResult: (p, out) => { if (p === pv.path) pv.snippet = out } }

    Column {
        anchors.fill: parent
        spacing: 12
        Image {
            width: parent.width
            height: pv.kind === "image" ? Math.min(240, parent.height - 120) : 0
            visible: pv.kind === "image"
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            sourceSize.width: 760
            // encode each segment: "#", "?" and "%" in a file name would otherwise break the URL
            source: pv.kind === "image" ? "file://" + pv.path.split("/").map(encodeURIComponent).join("/") : ""
        }
        Rectangle {
            width: parent.width
            height: pv.kind === "text" ? Math.min(240, parent.height - 120) : 0
            visible: pv.kind === "text"
            radius: 10
            color: Qt.alpha(pv.c.surface_container_high, 0.7)
            clip: true
            Text {
                anchors { fill: parent; margins: 10 }
                text: pv.snippet
                textFormat: Text.PlainText
                font.family: pv.api ? pv.api.monoFont : ""
                font.pixelSize: 11
                color: pv.c.on_surface_variant
                wrapMode: Text.WrapAnywhere
            }
        }
        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 80; height: 80
            visible: pv.kind !== "image" && pv.kind !== "text"
            sourceSize: Qt.size(160, 160)
            source: pv.api && pv.entry ? pv.api.icon(pv.entry.icon || Files.iconFor(pv.kind)) : ""   // same themed icon as the row
        }
        Text {
            width: parent.width
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            text: pv.entry ? pv.entry.title : ""
            font.family: pv.api ? pv.api.font : ""
            font.pixelSize: 17
            font.weight: Font.DemiBold
            color: pv.c.on_surface
        }
        Text {
            width: parent.width
            wrapMode: Text.WrapAnywhere
            horizontalAlignment: Text.AlignHCenter
            text: pv.entry ? pv.entry.subtitle : ""
            font.family: pv.api ? pv.api.font : ""
            font.pixelSize: 12
            color: pv.c.on_surface_variant
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            visible: pv.info !== ""
            text: pv.info
            font.family: pv.api ? pv.api.font : ""
            font.pixelSize: 12
            color: pv.c.on_surface_variant
            opacity: 0.8
        }
    }
}
