.pragma library
.import "match.js" as Match
// Ranking plocate output, plus file kinds/icons/sizes for rows and previews.

const IMAGE = ["png", "jpg", "jpeg", "webp", "gif", "svg", "bmp", "avif"]
const TEXT = ["md", "txt", "json", "js", "mjs", "ts", "qml", "lua", "py", "sh", "fish", "rs", "toml",
              "yaml", "yml", "conf", "ini", "css", "html", "c", "h", "cpp", "go", "log", "csv", "rasi"]

function rankPaths(paths, term, home) {
    const words = (term || "").trim().split(/\s+/).filter(w => w)
    const out = []
    for (const p of paths) {
        if (!p) continue
        const slash = p.lastIndexOf("/")
        const name = p.slice(slash + 1), dir = p.slice(0, slash)
        const rel = home && p.startsWith(home + "/") ? p.slice(home.length + 1) : p
        let s = Match.score(term, name)
        if (s <= 0 && words.length > 1) {
            s = 1
            for (const w of words) s = Math.min(s, Math.max(Match.score(w, name), 0.8 * Match.score(w, rel)))
        }
        if (s <= 0) continue
        if (/(^|\/)\./.test(rel)) s *= 0.4                              // hidden file or inside a hidden dir
        s *= 1 - Math.min(0.3, rel.split("/").length * 0.03)            // deeper = a little lower
        const shownDir = home && (dir === home || dir.startsWith(home + "/")) ? "~" + dir.slice(home.length) : dir
        out.push({ path: p, name: name, dir: shownDir, score: s })
    }
    out.sort((a, b) => b.score - a.score)
    return out
}

// From the name only (the row icon). Previews correct "folder" with stat.
function kindOf(name) {
    const dot = name.lastIndexOf(".")
    if (dot <= 0) return "other"   // README, Makefile, .bashrc; directories are found by stat
    const ext = name.slice(dot + 1).toLowerCase()
    if (IMAGE.indexOf(ext) >= 0) return "image"
    if (TEXT.indexOf(ext) >= 0) return "text"
    if (ext === "pdf") return "pdf"
    return "other"
}

function iconFor(kind) {
    return { folder: "folder", image: "image-x-generic", text: "text-x-generic", pdf: "application-pdf" }[kind]
        || "text-x-generic"
}

function humanSize(bytes) {
    if (bytes < 1024) return bytes + " B"
    const units = ["KB", "MB", "GB", "TB"]
    let v = bytes / 1024, i = 0
    while (v >= 1024 && i < units.length - 1) { v /= 1024; i++ }
    return v.toFixed(1) + " " + units[i]
}
