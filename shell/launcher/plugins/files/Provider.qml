// File names under $HOME, from the user plocate index (scripts/index-home.sh, refreshed every 15 min).
// One word = basename match; several words = each must appear somewhere in the path.
import QtQuick
import "../../core"
import "../../lib/files.js" as Files

ProviderBase {
    id: files
    readonly property string db: api.home + "/.cache/spotlight/home.db"
    function search(term, prefixed) {
        if (term.length < 2) { publish(term, []); return }
        const words = term.split(/\s+/).filter(w => w)
        // stat marks directories (folder icons), follows symlinks, and drops files deleted since indexing.
        job.request(term, ["sh", "-c", 'plocate "$@" | xargs -r -d "\\n" stat -L -c "%F%n" 2>/dev/null', "sh",
                           "-d", db, "-i", "-l", "1000"]
            .concat(words.length === 1 ? ["-b"] : []).concat(["--"]).concat(words))
    }
    function activate(item) { api.run(["xdg-open", item.path]) }

    LatestJob {
        id: job
        onResult: (term, output) => {
            const st = Files.parseStat(output)
            const ranked = Files.rankPaths(st.paths, term, files.api.home).slice(0, 50)
            files.publish(term, ranked.map(f => ({
                id: "file:" + f.path, path: f.path, title: f.name, subtitle: f.dir, isDir: !!st.dirs[f.path],
                icon: Files.fileIcon(f.path, !!st.dirs[f.path], files.api.home), score: f.score })))
        }
    }
}
