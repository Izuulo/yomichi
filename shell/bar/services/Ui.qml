// Which dropdown is open, on which screen, and under which pill (screen-local x and width of the pill).
// Plasma behaviour: clicking the open pill closes it, clicking another pill moves the dropdown there.
pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: root
    property string openId: ""
    property string screen: ""
    property real anchorX: 0
    property real anchorW: 0
    property string arg: ""          // e.g. the tray item a tray dropdown shows
    // screen -> "<module>@<screen>" of the pill the bar's glass draws as part of the open panel (pills style, also
    // while it closes): that pill hides its own background meanwhile. Set by core/Drawer.qml.
    property var drawn: ({})
    function setDrawn(scr, key) {
        if ((drawn[scr] || "") === key) return
        const o = Object.assign({}, drawn); o[scr] = key; drawn = o
    }

    function isOpen(id, scr) { return openId === id && screen === scr }
    function toggle(id, scr, x, w, a) {
        if (openId === id && screen === scr && (a || "") === arg) { close(); return }
        open(id, scr, x, w, a)
    }
    function open(id, scr, x, w, a) { screen = scr; anchorX = x; anchorW = w; arg = a || ""; openId = id }
    function close() { openId = "" }

    // pills register themselves so IPC (`open network`) can find where to drop down from
    property var pills: ({})
    function register(id, scr, item) { pills[id + "@" + scr] = item }
    function unregister(id, scr, item) { if (pills[id + "@" + scr] === item) delete pills[id + "@" + scr] }
}
