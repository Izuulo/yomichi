// Installed applications (.desktop entries), fuzzy-matched and boosted by how often/recently you open them.
import QtQuick
import Quickshell
import "../../core"
import "../../lib/match.js" as Match

ProviderBase {
    id: apps
    // DesktopEntries scans asynchronously after startup; redo the current search once it finishes.
    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() { if (apps.term !== "") apps.search(apps.term, apps.prefixed) }
    }
    function search(term, prefixed) {
        const out = []
        for (const e of DesktopEntries.applications.values) {
            if (e.noDisplay) continue
            const s = Match.best(term, [e.name, e.genericName, (e.keywords || []).join(";"), e.id])
            if (s <= 0) continue
            const key = "app:" + e.id
            out.push({ id: key, entryId: e.id, title: e.name, subtitle: e.genericName || "", icon: e.icon,
                       detail: e.comment || "", score: Math.min(1, s + apps.api.usageBoost(key)) })
        }
        publish(term, out)
    }
    function activate(item) {
        const e = DesktopEntries.byId(item.entryId)
        if (!e) return
        api.bumpUsage(item.id)
        e.execute()
    }
}
