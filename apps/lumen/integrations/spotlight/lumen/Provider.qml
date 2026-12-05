// "Ask Lumen" row: `?question` asks Lumen only; without the prefix the row sits just above Web, never Top Hit.
// Enter unfolds the Lumen face (Spotlight opens item.face with item.faceArg); Ctrl+Enter asks in the Lumen window.
import QtQuick
import "../../core"

ProviderBase {
    id: lumen
    readonly property string bin: api ? api.home + "/.local/bin/lumen" : "lumen"

    function search(term, prefixed) {
        const q = term.trim()
        if (!q) { publish(queryKey, []); return }
        publish(queryKey, [{
            id: "lumen",
            title: "Ask Lumen: “" + q + "”",
            subtitle: "Enter answers here · Ctrl+Enter opens Lumen",
            icon: "lumen",
            glyph: String.fromCodePoint(0xF0EB0),
            score: prefixed ? 1 : 0.02,
            noTop: !prefixed,
            face: "lumen",
            faceArg: q
        }])
    }

    // Spotlight opens the face itself on a plain Enter, so this runs only for Ctrl+Enter.
    function activate(item, mods) {
        api.run([bin, "open", "--ask", item.faceArg])
        api.close()
    }
}
