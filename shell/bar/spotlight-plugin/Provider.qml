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
        // wait for Spotlight to fade out first, like the actions provider's `delay`
        api.run(["sh", "-c", 'sleep 0.25; exec "$@"', "sh", api.home + "/.config/quickshell/menubar/scripts/bar.sh", "edit"])
    }
}
