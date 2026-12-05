// Your shortcuts from Settings: "gh" opens GitHub, "gh tokio" searches it, "ff" launches Firefox, "top" runs btop.
// Matching is in lib/shortcuts.js. weight 1.05 (plugin.json): an exact keyword beats an app of the same name.
import QtQuick
import Quickshell
import Quickshell.Io
import "../../core"
import "../../lib/shortcuts.js" as Shortcuts
import "../../lib/settings.js" as Settings

ProviderBase {
    id: sc
    property string browserIcon: "web-browser"
    Process {
        running: true
        command: ["xdg-settings", "get", "default-web-browser"]
        stdout: StdioCollector {
            onStreamFinished: {
                const e = DesktopEntries.byId(text.trim().replace(/\.desktop$/, ""))
                if (e && e.icon) sc.browserIcon = e.icon
            }
        }
    }
    function iconFor(r) {
        if (r.kind === "app") { const e = DesktopEntries.byId(r.run); return e && e.icon ? e.icon : "application-x-executable" }
        return r.kind === "url" ? browserIcon : "utilities-terminal"
    }
    function search(term) {
        const out = Shortcuts.match(api.settings.shortcuts, term)
        for (const r of out) {
            r.icon = iconFor(r)
            r.score = Math.min(1, r.score + api.usageBoost(r.key))
        }
        publish(term, out)
    }
    function activate(item) {
        api.bumpUsage(item.key)
        if (item.kind === "url") api.run(Settings.browserArgv(api.settings, item.run))
        else if (item.kind === "app") {
            const e = DesktopEntries.byId(item.run)
            if (e) e.execute()
            else api.run(["notify-send", "Spotlight", "No app with the id “" + item.run + "”"])
        } else api.run(["sh", "-c", item.run])
    }
}
