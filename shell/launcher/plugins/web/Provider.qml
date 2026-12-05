// Always the last row: search the web for what was typed. Never the Top Hit.
// "!" sends the query to the web only, so Enter searches straight away; a URL ("!github.com") opens that site.
// Results open in the browser and search engine chosen in Settings (Web tab).
// The icon is the default browser's own (from the icon theme), like Spotlight's "Search the web" row.
import QtQuick
import Quickshell
import Quickshell.Io
import "../../core"
import "../../lib/web.js" as Web
import "../../lib/settings.js" as Settings
import "../../lib/shortcuts.js" as Shortcuts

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
        const out = []
        const url = Web.toUrl(term)
        if (url) out.push({ id: "web:url", title: "Open " + term, subtitle: url, icon: browserIcon,
                            glyph: String.fromCodePoint(0xF0337), score: 0.02, noTop: true, url: url })
        const engine = api.settings.web.engine
        out.push({ id: "web", title: "Search the web for “" + term + "”", subtitle: Settings.engineName(engine),
                   icon: browserIcon, glyph: String.fromCodePoint(0xF059F), score: 0.01, noTop: true,
                   url: Shortcuts.expand(engine, term, "url") })
        publish(term, out)
    }
    function activate(item) { api.run(Settings.browserArgv(api.settings, item.url)) }
}
