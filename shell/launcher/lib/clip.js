.pragma library
// Clipboard history (cliphist) for the # plugin: parse `cliphist list`, turn entries into result rows.

const IMAGE_RE = /^\[\[ binary data (.+?) (\w+) (\d+)x(\d+) \]\]$/

// `cliphist list` prints "<id>\t<preview>" per entry, newest first; the preview is one line, cut at 100 chars.
// `line` is the raw line: cliphist decode/delete read it back on stdin.
function parse(text) {
    const out = []
    for (const line of String(text || "").split("\n")) {
        const tab = line.indexOf("\t")
        if (tab <= 0) continue
        const id = line.slice(0, tab)
        if (!/^\d+$/.test(id)) continue
        const preview = line.slice(tab + 1)
        const m = IMAGE_RE.exec(preview)
        out.push(m ? { id: id, line: line, text: "", isImage: true, size: m[1], mime: m[2], w: Number(m[3]), h: Number(m[4]) }
                   : { id: id, line: line, text: preview, isImage: false, size: "", mime: "", w: 0, h: 0 })
    }
    return out
}

function row(e) {
    if (e.isImage)
        return { title: "Image", subtitle: e.w + "×" + e.h + " · " + String(e.mime).toUpperCase() + " · " + e.size,
                 icon: "image-x-generic" }
    const t = String(e.text || "").trim()
    return { title: t || "(blank)", subtitle: "Text", icon: "text-x-generic" }
}

// "2 lines · 5 chars" for the full decoded text (a trailing newline doesn't start a line).
function stats(text) {
    const s = String(text || "")
    const body = s.endsWith("\n") ? s.slice(0, -1) : s
    const lines = body === "" ? 0 : body.split("\n").length
    return (lines > 1 ? lines + " lines · " : "") + s.length + " chars"
}

function cachePath(home, e) {
    return home + "/.cache/spotlight/clip/" + e.id + "." + (e.mime || "img")
}
