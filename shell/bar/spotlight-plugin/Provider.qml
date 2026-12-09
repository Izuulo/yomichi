// menubar's Spotlight plugin (symlinked in as spotlight/plugins/menubar): one result, "Edit Bar", which puts every
// monitor's bar into edit mode (bar.sh edit: starts menubar first when waybar runs).
import QtQuick
import "../../core"
import "../../lib/match.js" as Match

ProviderBase {
    id: p
    readonly property string words: "bar settings menubar edit bar panel top bar modules pills waybar"
    function search(term, prefixed) {
        const s = term ? Match.best(term, ["Edit Bar", "Bar Settings", p.words]) : 0
        publish(term, s > 0 ? [{ id: "menubar:edit", title: "Edit Bar", subtitle: "Arrange the bar on the desktop",
                                  icon: "preferences-desktop", glyph: String.fromCodePoint(0xF0CB6), score: s }] : [])
    }
    function activate(item) {
        // straight to the running bar over IPC, so the panel shows while Spotlight fades (bar.sh only when menubar isn't up)
        api.run(["sh", "-c", 'qs -c menubar ipc call menubar edit 2>/dev/null || exec "$1" edit', "sh",
                 api.home + "/.config/quickshell/menubar/scripts/bar.sh"])
    }
}
