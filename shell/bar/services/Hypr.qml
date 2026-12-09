// Hyprland state the bar needs beyond Quickshell.Hyprland: the linked/unlinked flag and the desktop count,
// read from the same files as hyprland.lua (toggle_link, spaces_add/remove) and the overview.
// hyprland.lua pokes `qs -c menubar ipc call menubar refresh` on toggle; workspace events re-read too.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../lib/screens.js" as Screens

Singleton {
    id: root
    // the main screen (default bar, notification popups): picked from geometry (lib/screens.js); MENUBAR_MAIN=<name> for tests
    readonly property string main: Quickshell.env("MENUBAR_MAIN") || Screens.primary(Quickshell.screens)
    readonly property int link: 5              // most desktops per monitor (LINK in hyprland.lua)
    // monitor -> offset of its desktops (offset+1 .. offset+spaces), from Hyprland's workspace rules
    property var offsets: ({})
    property int spaces: 5
    property bool unlinked: false

    function dispatch(lua) { Quickshell.execDetached(["hyprctl", "dispatch", lua]) }
    function focusWorkspace(id) { dispatch("hl.dsp.focus({ workspace = " + id + " })") }
    function toggleLink() { Quickshell.execDetached(["hyprctl", "eval", "toggle_workspace_link()"]); later.restart() }
    function addDesktop() { Quickshell.execDetached(["hyprctl", "repl", "return spaces_add()"]); later.restart() }
    function removeDesktop(k) { Quickshell.execDetached(["hyprctl", "repl", "return spaces_remove(" + k + ")"]); later.restart() }
    Timer { id: later; interval: 250; onTriggered: { Hyprland.refreshWorkspaces(); root.refresh() } }
    // window border thickness (px): ~/.local/state/yomichi/border-size, read by hyprland.lua on every reload;
    // setBorder applies it to the running Hyprland at once and saves it
    readonly property string borderPath: Quickshell.env("HOME") + "/.local/state/yomichi/border-size"
    property int borderSize: 3
    function applyBorder(n) { dispatchEval("hl.config({ general = { border_size = " + n + " } })") }
    function setBorder(n) {
        n = Math.max(0, Math.min(10, Math.round(n)))
        borderSize = n
        applyBorder(n)
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s\\n" "$2" > "$1"', "sh", borderPath, String(n)])
    }
    function dispatchEval(lua) { Quickshell.execDetached(["hyprctl", "eval", lua]) }
    FileView {
        path: root.borderPath
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
        onLoaded: { const n = parseInt(text()); if (n >= 0 && n <= 10) root.borderSize = n }
    }
    function missionControl() { Quickshell.execDetached(["sh", "-c", "$HOME/.config/hypr/scripts/overview.sh"]) }

    // offset of a monitor's desktops: 0 for a monitor without numbered workspace rules
    function offset(monName) { return offsets[monName] || 0 }
    // the overview's workspace pill (shell/overview/LinkBar.qml, 34 px, its own exclusive zone) sits at the top of a
    // monitor whose desktops don't start at 1 while workspaces are unlinked; the bar moves down below it
    function linkBarHeight(monName) { return unlinked && offset(monName) > 0 ? 34 : 0 }

    function refresh() { linkCheck.running = true; spacesFile.reload(); if (!rules.running) rules.running = true }

    Process {
        id: rules
        command: ["hyprctl", "workspacerules", "-j"]
        stdout: StdioCollector {
            onStreamFinished: { try { root.offsets = Screens.offsets(JSON.parse(text)) } catch (e) {} }
        }
    }

    Process {
        id: linkCheck
        command: ["test", "-e", Quickshell.env("HOME") + "/.cache/hypr-workspaces-unlinked"]
        onExited: code => root.unlinked = code === 0
    }
    FileView {
        id: spacesFile
        path: Quickshell.env("HOME") + "/.cache/hypr-spaces"
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
        onLoaded: { const n = parseInt(text()); if (n >= 1 && n <= root.link) root.spaces = n }
    }
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (ev.name === "workspace" || ev.name === "workspacev2" || ev.name === "focusedmon" || ev.name === "focusedmonv2") linkCheck.running = true
            if ((ev.name === "configreloaded" || ev.name === "monitoraddedv2" || ev.name === "monitorremovedv2") && !rules.running) rules.running = true
            // switching desktops (keyboard, Mission Control) closes an open dropdown, like clicking away
            if (ev.name === "workspacev2" && Ui.openId !== "") Ui.close()
        }
    }
    Component.onCompleted: refresh()
}
