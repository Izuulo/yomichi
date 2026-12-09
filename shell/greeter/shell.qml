// Login screen (greetd greeter) that looks exactly like the lock screen: it reuses LockSurface/Cat/Digit/
// MediaCard from ~/.config/quickshell/lockscreen, copied next to this file by sync.sh.
// Runs inside a throwaway Hyprland as the `greeter` user (see hyprland.lua / session.sh), from
// /var/lib/qs-greeter. Typing the password + Enter logs `user` into Hyprland.
// Preview without greetd:   QS_LOCK_PREVIEW=1 QS_LOCK_PAM=ok|deny qs -p <dir>   (fake auth, opens a window)
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Greetd

ShellRoot {
    id: root

    readonly property bool preview: Quickshell.env("QS_LOCK_PREVIEW") === "1"
    readonly property string fakePam: Quickshell.env("QS_LOCK_PAM") ?? ""
    readonly property string dataDir: Quickshell.env("QS_GREETER_DATA") ?? "/var/lib/qs-greeter"
    readonly property string user: Quickshell.env("QS_GREETER_USER") ?? "@GREETER_USER@"  // sync.sh fills in the user
    // yomichi-session runs Hyprland in a loop so `dots switch` can swap profiles without a logout (bin/yomichi-session).
    // Plain start-hyprland when it isn't installed. One path, no arguments: greetd joins the command with spaces (user-session.sh).
    // safeMode: the last login ended within 10 s (this greeter started right after launching it), so this one starts
    // plain Hyprland instead of looping back here silently. tests/greeter.test.sh checks this line.
    readonly property var sessionCmd: safeMode ? ["start-hyprland"] : [root.dataDir + "/user-session.sh"]
    readonly property string cacheDir: Quickshell.env("XDG_CACHE_HOME") ?? "/var/cache/qs-greeter"
    property bool safeMode: false
    readonly property var sessionEnv: ["XDG_SESSION_TYPE=wayland", "XDG_CURRENT_DESKTOP=Hyprland", "XDG_SESSION_DESKTOP=Hyprland"]
    // The screen with the clock and password field (the only one with any login UI): the landscape screen with the largest logical area (ties: leftmost,
    // then topmost), else the first screen; QS_LOCK_MAIN=<name> overrides. Re-evaluated when monitors come and go.
    // Same rule as menubar's lib/screens.js.
    readonly property string mainScreen: {
        const env = Quickshell.env("QS_LOCK_MAIN") ?? ""
        const all = Quickshell.screens
        if (env && all.some(s => s.name === env)) return env
        let best = null
        for (const s of all) {
            if (s.width < s.height) continue
            const a = s.width * s.height, b = best ? best.width * best.height : -1
            if (a > b || (a === b && (s.x < best.x || (s.x === best.x && s.y < best.y)))) best = s
        }
        return (best ?? all[0])?.name ?? ""
    }
    readonly property string wallpaper: "file://" + dataDir + "/wallpaper"
    readonly property string hintText: "type to log in"

    // ---- shared state (same interface LockSurface expects from the lock screen) ----
    property string buffer: ""
    property bool authenticating: false
    property bool unlocking: false
    property int failures: 0
    property string message: ""
    property real lastKey: 0
    signal failed()
    signal keyTyped()

    property var colors: ({
        primary: "#aec9eb", on_primary: "#0c0e12", primary_container: "#2a3a4f", secondary: "#bcc7db",
        tertiary: "#d8bde3", surface: "#111318", surface_container: "#1d2024", surface_container_high: "#272a2f",
        on_surface: "#e2e2e9", on_surface_variant: "#c3c6cf", outline: "#8d9199", error: "#ffb4ab"
    })
    FileView {
        id: lastLaunch
        path: root.cacheDir + "/last-launch"
        blockLoading: true
        blockWrites: true                   // written right before Greetd.launch quits qs
        printErrors: false
        onLoaded: {
            const t = parseInt(text())
            if (!root.preview && t > 0 && Date.now() - t < 10000) {
                root.safeMode = true
                root.message = "your last login closed at once: this one starts plain Hyprland"
            }
        }
    }
    FileView {
        path: root.dataDir + "/colors.json"
        blockLoading: true
        printErrors: false
        onLoaded: { try { root.colors = Object.assign({}, root.colors, JSON.parse(text())) } catch (e) {} }
    }

    function handleKey(event) {
        if (unlocking) return
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            tryUnlock()
        } else if (event.key === Qt.Key_Escape) {
            buffer = ""
        } else if (event.key === Qt.Key_Backspace) {
            buffer = (event.modifiers & Qt.ControlModifier) ? "" : buffer.slice(0, -1)
        } else if (event.text.length > 0 && event.text.charCodeAt(0) >= 32 && !authenticating) {
            buffer += event.text
        } else {
            return
        }
        lastKey = Date.now()
        message = ""
        keyTyped()
        event.accepted = true
    }

    // ---- auth ----
    function tryUnlock() {
        if (buffer.length === 0 || authenticating) return
        authenticating = true
        message = ""
        if (preview) { fakeAuth.start(); return }
        if (!Greetd.available) { fail("greetd not available"); return }
        // a session from an earlier failed try may still be open; start clean every time
        if (Greetd.state !== GreetdState.Inactive) Greetd.cancelSession()
        Greetd.createSession(user)          // -> authMessage asks for the password -> respond()
    }
    function fail(msg) {
        authenticating = false
        failures += 1
        buffer = ""
        message = msg
        failed()
    }
    function finishUnlock() {
        unlocking = true
        launchTimer.start()
    }
    Timer {
        id: launchTimer
        interval: 420                       // let the exit animation play
        onTriggered: {
            if (root.preview) { Qt.quit(); return }
            lastLaunch.setText(String(Date.now()))
            Greetd.launch(root.sessionCmd, root.sessionEnv, true)   // quits qs; session.sh then stops Hyprland
        }
    }

    Connections {
        target: Greetd
        enabled: !root.preview
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (responseRequired) Greetd.respond(root.buffer)
            else if (error && message.length > 0) root.message = message   // e.g. pam_faillock "account locked"
            else Greetd.respond("")                                            // info message: acknowledge
        }
        function onAuthFailure(message) {
            root.fail(message && message.length > 0 && !/auth/i.test(message) ? message : "wrong password")
        }
        function onReadyToLaunch() {
            root.authenticating = false
            root.finishUnlock()
        }
        function onError(error) {
            Greetd.cancelSession()
            root.fail("greetd: " + error)
        }
    }

    Timer {
        id: fakeAuth
        interval: 700
        onTriggered: {
            if (root.fakePam === "ok") { root.authenticating = false; root.finishUnlock() }
            else root.fail("wrong password")
        }
    }

    // ---- login UI on the main screen only; every other monitor is switched off while the login screen is up ----
    // Switching off is done in the greeter's own Hyprland (hyprctl eval, no root, no /etc change); the session's Hyprland
    // starts fresh and brings every monitor back. Until a monitor is off (or if hyprctl fails) it gets a plain black
    // window, never a login UI. Only the main screen takes the keyboard. mainScreen is always a connected screen when
    // there is one (unplugged ASUS, all-portrait layouts: the first screen), and isMainScreen covers screens that report
    // no name, so a login screen is always there. If the main screen goes away, `hyprctl reload` re-applies every
    // monitor rule (switching the others back on) and the rule above picks a new main one.
    // QS_GREETER_KEEP_OTHERS=1 leaves the other monitors on (black).
    function isMainScreen(s) {
        return root.mainScreen !== "" ? s?.name === root.mainScreen : s === Quickshell.screens[0]
    }
    property var offByUs: []
    property string mainSeen: ""
    function syncMonitors() {
        if (preview || Quickshell.env("QS_GREETER_KEEP_OTHERS") === "1") return
        const names = Quickshell.screens.map(s => s.name)
        if (offByUs.length > 0 && !names.includes(mainSeen)) {
            offByUs = []
            mainSeen = ""
            Quickshell.execDetached(["hyprctl", "reload"])
            return
        }
        if (mainScreen === "" || !names.includes(mainScreen)) return
        mainSeen = mainScreen
        const off = offByUs.slice()
        for (const n of names) {
            if (n === "" || n === mainScreen) continue
            if (!off.includes(n)) off.push(n)
            Quickshell.execDetached(["hyprctl", "eval", 'hl.monitor({ output = "' + n + '", disabled = true })'])
        }
        offByUs = off
    }
    Timer { id: syncSoon; interval: 400; onTriggered: root.syncMonitors() }
    Connections {
        target: Quickshell
        function onScreensChanged() { syncSoon.restart() }
    }
    Component.onCompleted: syncSoon.start()

    Variants {
        model: root.preview ? [] : Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            readonly property bool isMain: root.isMainScreen(modelData)
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: isMain ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            WlrLayershell.namespace: "qs-greeter"
            color: "black"
            // Loader: other screens never build a LockSurface (no wallpaper decode, no clock, no focus scope)
            Loader {
                anchors.fill: parent
                active: win.isMain
                sourceComponent: LockSurface { lockRoot: root; isMain: true }
            }
        }
    }

    Loader {
        active: root.preview
        sourceComponent: FloatingWindow {
            implicitWidth: 1600
            implicitHeight: 900
            title: "greeter preview"
            color: "black"
            LockSurface { anchors.fill: parent; lockRoot: root; isMain: true }
        }
    }
}
