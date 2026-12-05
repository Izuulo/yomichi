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
        job.request(term, ["plocate", "-d", db, "-i", "-l", "1000"]
            .concat(words.length === 1 ? ["-b"] : []).concat(["--"]).concat(words))
    }
    function activate(item) { api.run(["xdg-open", item.path]) }

    LatestJob {
        id: job
        onResult: (term, output) => {
            const ranked = Files.rankPaths(output.split("\n"), term, files.api.home).slice(0, 50)
            files.publish(term, ranked.map(f => ({
                id: "file:" + f.path, path: f.path, title: f.name, subtitle: f.dir,
                icon: Files.iconFor(Files.kindOf(f.name)), score: f.score })))
        }
    }
}
