// Always the last row: search the web for what was typed. Never the Top Hit.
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
        publish(term, [{ id: "web", title: "Search the web for “" + term + "”", subtitle: "DuckDuckGo",
                         icon: browserIcon, glyph: String.fromCodePoint(0xF059F), score: 0.01, noTop: true,
                         url: "https://duckduckgo.com/?q=" + encodeURIComponent(term) }])
    }
    function activate(item) { api.run(["xdg-open", item.url]) }
}
