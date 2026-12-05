// Always the last row: search the web for what was typed. Never the Top Hit.
// "!" sends the query to the web only, so Enter searches straight away. Results open in Brave.
// The icon is the default browser's own (from the icon theme), like Spotlight's "Search the web" row.
import QtQuick
import Quickshell
import Quickshell.Io
import "../../core"

ProviderBase {
    id: web
    property string browserIcon: "web-browser"
    Process {
        running: true
        command: ["xdg-settings", "get", "default-web-browser"]
        stdout: StdioCollector {
            onStreamFinished: {
                const e = DesktopEntries.byId(text.trim().replace(/\.desktop$/, ""))
                if (e && e.icon) web.browserIcon = e.icon
            }
        }
    }
    function search(term, prefixed) {
        if (!term) { publish(term, []); return }   // a bare "!" has nothing to search for yet
        publish(term, [{ id: "web", title: "Search the web for “" + term + "”", subtitle: "Brave Search",
                         icon: browserIcon, glyph: String.fromCodePoint(0xF059F), score: 0.01, noTop: true,
                         url: "https://search.brave.com/search?q=" + encodeURIComponent(term) }])
    }
    function activate(item) { api.run(["brave", item.url]) }
}
