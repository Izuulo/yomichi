// Emoji picker, only behind the ; prefix. ";fire" lists matches, Enter copies the emoji (no paste).
// Recently picked emoji come first when the bar holds just ";". Data: emojis.txt next to this file ("<glyph> <name keywords>").
import QtQuick
import Quickshell.Io
import "../../core"
import "../../lib/emoji.js" as Emoji

ProviderBase {
    id: em
    property var entries: []

    FileView {
        id: file
        path: Qt.resolvedUrl("emojis.txt").toString().replace("file://", "")
        onLoaded: { em.entries = Emoji.order(Emoji.parse(file.text())); if (em.prefixed) em.search(em.term, true) }
    }

    function search(term, prefixed) {
        if (!prefixed) { publish(queryKey, []); return }
        const out = []
        if (!term) {
            // ";" alone: what you picked before, newest and most used first
            for (const e of entries) {
                const b = api.usageBoost("emoji:" + e.glyph)
                if (b > 0) out.push({ e, b })
            }
            out.sort((a, b) => b.b - a.b)
            publish(queryKey, out.slice(0, 20).map(x => row(x.e, 0.5 + x.b)))
            return
        }
        publish(queryKey, Emoji.search(entries, term, 50).map(h => row(h.entry, Math.min(1, h.score + api.usageBoost("emoji:" + h.entry.glyph)))))
    }
    function row(e, score) {
        return { id: "emoji:" + e.glyph, glyph: e.glyph, title: Emoji.title(e), subtitle: e.name, emoji: e.glyph, noTop: true, score }
    }
    function activate(item) {
        api.bumpUsage("emoji:" + item.emoji)
        api.copy(item.emoji)
    }
}
