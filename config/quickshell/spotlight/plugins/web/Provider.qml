// Always the last row: search the web for what was typed. Never the Top Hit.
import QtQuick
import "../../core"

ProviderBase {
    function search(term, prefixed) {
        publish(term, [{ id: "web", title: "Search the web for “" + term + "”", subtitle: "DuckDuckGo",
                         glyph: String.fromCodePoint(0xF059F), score: 0.01, noTop: true,
                         url: "https://duckduckgo.com/?q=" + encodeURIComponent(term) }])
    }
    function activate(item) { api.run(["xdg-open", item.url]) }
}
