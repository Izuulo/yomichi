// Notifications. menubar is the notification daemon only when settings.notifications.server is on (mako otherwise;
// only one program can own org.freedesktop.Notifications). New ones pop up under the bar unless Do Not Disturb is
// on; all of them go into `history` (newest first, at most 60) until cleared.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: root
    readonly property bool server: Config.settings.notifications.server
    // the dev copy never takes the bus from the real bar, but still shows (fake) notifications
    readonly property bool shows: server || Config.dev
    readonly property bool dnd: Config.settings.notifications.dnd
    property var history: []      // [{ key, app, icon, image, summary, body, time, urgency, n (live Notification or null) }]
    property var popups: []       // same objects, currently shown
    property int unread: 0
    property int seq: 0
    property date now: new Date()   // ticks every 30 s so the cards' "2 min" stays current
    Timer { interval: 30000; running: root.history.length > 0; repeat: true; onTriggered: root.now = new Date() }

    // stop mako and own the notification bus from now on (saved, so it sticks across restarts)
    function takeOver() {
        Quickshell.execDetached(["sh", "-c", "pkill -x mako; true"])
        Config.set("notifications.server", true)
    }
    function setDnd(v) { Config.set("notifications.dnd", v) }
    function markRead() { unread = 0 }
    function clear() {
        history.forEach(h => { if (h.n) h.n.dismiss() })
        history = []; popups = []; unread = 0
    }
    function remove(h) {
        if (h.n) h.n.dismiss()
        history = history.filter(x => x.key !== h.key)
        popups = popups.filter(x => x.key !== h.key)
    }
    function closePopup(h) { popups = popups.filter(x => x.key !== h.key) }
    function dismissAll() { popups.forEach(h => { if (h.n) h.n.dismiss() }); popups = [] }
    function restore() { if (history.length) popups = [history[0]].concat(popups.filter(x => x.key !== history[0].key)) }
    // a fake notification (no app behind it), for checking the look: `ipc call menubar testNotification ...`
    function fake(app, summary, body, critical) {
        add({ key: ++seq, app: app, icon: "", image: "", summary: summary, body: body, time: new Date(),
              urgency: critical ? NotificationUrgency.Critical : NotificationUrgency.Normal, n: null, timeout: critical ? 0 : 8000 })
    }
    function add(h) {
        history = [h].concat(history).slice(0, 60)
        unread++
        if (!dnd || h.urgency === NotificationUrgency.Critical) popups = [h].concat(popups).slice(0, 4)
    }
    function invoke(h, action) {
        action.invoke()
        remove(h)
    }

    LazyLoader {
        active: root.server && !Config.dev
        NotificationServer {
            keepOnReload: false
            bodySupported: true
            bodyMarkupSupported: false
            actionsSupported: true
            imageSupported: true
            persistenceSupported: true
            onNotification: n => {
                n.tracked = true
                const h = { key: ++root.seq, app: n.appName, icon: n.appIcon, image: n.image, summary: n.summary, body: n.body,
                            time: new Date(), urgency: n.urgency, n: n, timeout: n.expireTimeout }
                n.closed.connect(() => { h.n = null })
                root.add(h)
            }
        }
    }
    function ago(t, now) {
        const s = Math.floor(((now || new Date()).getTime() - t.getTime()) / 1000)
        if (s < 60) return "now"
        if (s < 3600) return Math.floor(s / 60) + " min"
        if (s < 86400) return Math.floor(s / 3600) + " h"
        return Qt.formatDate(t, "d MMM")
    }
}
