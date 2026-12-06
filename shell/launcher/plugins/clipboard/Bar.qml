// The # bar: takes no room; Shift+Delete removes the selected clipboard entry.
import QtQuick

Item {
    id: bar
    property var api
    readonly property var pv: api ? api.provider("clipboard") : null
    function barKey(e) {
        if (e.key !== Qt.Key_Delete || !(e.modifiers & Qt.ShiftModifier) || !pv || !api) return false
        const it = api.selectedItem
        return !!(it && it.plugin === "clipboard" && pv.remove(it))
    }
}
