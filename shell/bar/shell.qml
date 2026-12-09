// menubar: a Quickshell bar replacing waybar, with Plasma-style dropdowns under every pill.
// Daemon: `qs -c menubar -d -n` (scripts/start.sh). Settings: ~/.config/menubar/settings.json (Spotlight: "bar settings").
// IPC: qs -c menubar ipc call menubar open <module> | close | edit | done | toggle <module> | refresh | restoreNotification | dismissNotifications | testNotification
// MENUBAR_DEV=1: no exclusive zone, no focus grab, own namespaces (for testing next to the real bar).
//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Io
import qs.services
import qs.core
import "lib/modules.js" as Modules

ShellRoot {
    id: root

    Variants {
        model: Quickshell.screens.filter(s => !!Config.bars[s.name])
        delegate: Component {
            Scope {
                id: perScreen
                required property var modelData
                Bar { id: bar; modelData: perScreen.modelData }
                // the dev copy reserves nothing (it sits next to the real bar)
                LazyLoader {
                    active: !Config.dev
                    Zones { screen: perScreen.modelData; top: Config.barHeight; frame: bar.frame }
                }
            }
        }
    }
    // clicks on the other monitor close the dropdown too
    Variants { model: Quickshell.screens; delegate: Component { ClickCatcher {} } }
    // bar edit mode: a full-screen layer per monitor (only while editing)
    Variants { model: Quickshell.screens; delegate: Component { EditOverlay {} } }
    NotifPopups {}

    IpcHandler {
        target: "menubar"
        // opens a module's dropdown under its pill on the main screen (or where it is), e.g. `open network`
        function open(id: string): void { root.openAt(id, true) }
        function toggle(id: string): void { root.openAt(id, false) }
        // open with an argument, e.g. `openWith tray <item id>` for that tray icon's menu, `openWith tray "*"` for hidden icons
        function openWith(id: string, arg: string): void {
            const mon = root.monFor(id)
            const p = mon ? Ui.pills[id + "@" + mon] : null
            if (!p || !p.visible) return
            const at = p.mapToItem(null, 0, 0)
            Ui.open(id, mon, at.x, p.width * Config.barScale, arg)
        }
        function close(): void { Ui.close() }
        // bar edit mode on every monitor; the add panel opens on the focused one ("bar settings" in Spotlight)
        function edit(): void { Edit.start("") }
        function done(): void { Edit.done() }
        function refresh(): void { Hypr.refresh() }
        function restoreNotification(): void { Notifs.restore() }
        function dismissNotifications(): void { Notifs.dismissAll() }
        // a sample notification for checking the look, e.g. `testNotification Firefox "Download done" "song.mp3" false`
        function testNotification(app: string, summary: string, body: string, critical: bool): void { Notifs.fake(app, summary, body, critical) }
        function state(): string { return JSON.stringify({ net: { iface: Net.iface, ip: Net.ip, active: Net.active ? Net.active.name : null, down: Net.down }, open: Ui.openId, tray: SystemTray.items.values.map(i => i.id), screen: Ui.screen, unlinked: Hypr.unlinked, spaces: Hypr.spaces, settings: Config.settings }) }
    }
    // the pill's position is only known to the pill; without one (module off), open at the right edge
    // which bar to open a module on: the main monitor's if it has the pill, else the first bar that does
    function monFor(id) {
        const mons = Object.keys(Config.bars).sort((a, b) => (b === Hypr.main) - (a === Hypr.main))
        return mons.find(m => { const p = Ui.pills[id + "@" + m]; return p && p.visible }) || mons[0] || ""
    }
    function openAt(id, force) {
        if (!Modules.byId(id)) return
        const mon = monFor(id)
        if (!mon) return
        const p = Ui.pills[id + "@" + mon]
        if (p && p.visible) { if (force && Ui.openId === id) return; p.toggle(); return }
        const scr = Quickshell.screens.find(s => s.name === mon)
        if (!scr) return
        Ui.open(id, mon, scr.width - 340, 300, "")
    }
    // a monitor unplugged while its dropdown is open: close it, or the other screens' click catchers stay up
    Connections {
        target: Quickshell
        function onScreensChanged() { if (Ui.openId !== "" && !Quickshell.screens.some(s => s.name === Ui.screen)) Ui.close() }
    }
}
