// Custom lock screen. Run: `qs -c lockscreen` (locks immediately, quits after unlock).
// Preview without locking:   QS_LOCK_PREVIEW=1 qs -c lockscreen
//   QS_LOCK_PAM=ok|deny    preview only: fake PAM that always accepts / always rejects
// Colours: colors.json, written by matugen (template quickshell-lock-colors.json) on every wallpaper change.
// Launched through ~/.config/hypr/scripts/lock.sh, which falls back to hyprlock if this fails to lock.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam

ShellRoot {
    id: root

    readonly property bool preview: Quickshell.env("QS_LOCK_PREVIEW") === "1"
    readonly property string fakePam: Quickshell.env("QS_LOCK_PAM") ?? ""
    readonly property string home: Quickshell.env("HOME")
    // The screen with the clock and password field: the landscape screen with the largest logical area (ties: leftmost,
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
    readonly property string wallpaper: "file://" + home + "/.cache/hypr-wallpaper-current"

    // ---- shared state (every screen shows the same thing) ----
    property string buffer: ""
    property bool authenticating: false
    property bool unlocking: false
    property int failures: 0
    property string message: ""
    property real lastKey: 0          // ms timestamp of the last key, drives the cat
    signal failed()
    signal keyTyped()

    // ---- colours ----
    property var colors: ({
        primary: "#aec9eb", on_primary: "#0c0e12", primary_container: "#2a3a4f", secondary: "#bcc7db",
        tertiary: "#d8bde3", surface: "#111318", surface_container: "#1d2024", surface_container_high: "#272a2f",
        on_surface: "#e2e2e9", on_surface_variant: "#c3c6cf", outline: "#8d9199", error: "#ffb4ab"
    })
    FileView {
        id: colorFile
        path: root.home + "/.config/quickshell/lockscreen/colors.json"
        blockLoading: true
        printErrors: false
        onLoaded: { try { root.colors = Object.assign({}, root.colors, JSON.parse(text())) } catch (e) {} }
    }

    // ---- input ----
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

    function tryUnlock() {
        if (buffer.length === 0 || authenticating) return
        authenticating = true
        message = ""
        if (!pam.start()) { authenticating = false; message = "couldn't start PAM" }
    }

    function finishUnlock() {
        unlocking = true
        unlockTimer.start()
    }
    Timer {
        id: unlockTimer
        interval: 420          // let the exit animation play
        onTriggered: {
            if (root.preview) { Qt.quit(); return }
            unlockedMarker.setText("1")   // tells lock.sh this was a real unlock, not a crash
            lock.locked = false
            Qt.quit()
        }
    }

    PamContext {
        id: pam
        config: root.preview && root.fakePam !== "" ? "preview-" + root.fakePam : "hyprlock"
        configDirectory: root.preview && root.fakePam !== "" ? root.home + "/.config/quickshell/lockscreen/pam" : "/etc/pam.d"
        onResponseRequiredChanged: {
            if (responseRequired) respond(root.buffer)
        }
        onCompleted: result => {
            root.authenticating = false
            if (result === PamResult.Success) {
                root.finishUnlock()
            } else {
                root.failures += 1
                root.buffer = ""
                root.message = result === PamResult.MaxTries ? "too many tries, wait a bit" : "wrong password"
                root.failed()
            }
        }
        onError: error => {
            root.authenticating = false
            root.buffer = ""
            root.message = "auth error: " + PamError.toString(error)
            root.failed()
        }
        onMessageChanged: {
            // pam_faillock etc. explain themselves here ("account locked for N minutes")
            if (messageIsError && message.length > 0) root.message = message
        }
    }

    // ---- preview-only demo: QS_LOCK_DEMO=1 types a fake password and submits it ----
    Timer {
        property int n: 0
        running: root.preview && Quickshell.env("QS_LOCK_DEMO") === "1"
        interval: n === 0 ? 1500 : 160
        repeat: true
        onTriggered: {
            n += 1
            if (n <= 8) { root.buffer += "x"; root.lastKey = Date.now(); root.keyTyped() }
            else { stop(); root.tryUnlock() }
        }
    }

    // ---- the real lock ----
    WlSessionLock {
        id: lock
        locked: !root.preview
        onSecureChanged: {
            // lock.sh waits for this marker before trusting us (otherwise it falls back to hyprlock)
            if (secure) markerWriter.running = true
        }
        WlSessionLockSurface {
            color: "black"
            LockSurface { anchors.fill: parent; lockRoot: root; isMain: screen?.name === root.mainScreen }
        }
    }
    FileView {
        id: unlockedMarker
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/qs-lockscreen.unlocked"
        blockWrites: true
        printErrors: false
    }
    // Self-test only (env can't be set from the locked screen): unlock by itself after N seconds
    Timer {
        running: !root.preview && lock.secure && Number(Quickshell.env("QS_LOCK_SELFTEST") ?? 0) > 0
        interval: Number(Quickshell.env("QS_LOCK_SELFTEST") ?? 0) * 1000
        onTriggered: root.finishUnlock()
    }
    Process {
        id: markerWriter
        command: ["sh", "-c", "touch \"$XDG_RUNTIME_DIR/qs-lockscreen.locked\""]
    }

    // ---- preview window ----
    Loader {
        active: root.preview
        sourceComponent: FloatingWindow {
            implicitWidth: 1600
            implicitHeight: 900
            title: "lockscreen preview"
            color: "black"
            LockSurface { anchors.fill: parent; lockRoot: root; isMain: true }
        }
    }
}
