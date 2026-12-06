// Hyprland state the bar needs beyond Quickshell.Hyprland: the linked/unlinked flag and the desktop count,
// read from the same files as hyprland.lua (toggle_link, spaces_add/remove) and the overview.
// hyprland.lua pokes `qs -c menubar ipc call menubar refresh` on toggle; workspace events re-read too.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: root
    readonly property string main: Quickshell.env("MENUBAR_MAIN") || "DP-3"   // MENUBAR_MAIN=DP-1 for tests
    readonly property string side: "DP-1"
    readonly property int link: 5              // LG desktops are link+1 .. link+spaces
    property int spaces: 5
    property bool unlinked: false

    function dispatch(lua) { Quickshell.execDetached(["hyprctl", "dispatch", lua]) }
    function focusWorkspace(id) { dispatch("hl.dsp.focus({ workspace = " + id + " })") }
    function toggleLink() { Quickshell.execDetached(["hyprctl", "eval", "toggle_workspace_link()"]); later.restart() }
    function addDesktop() { Quickshell.execDetached(["hyprctl", "repl", "return spaces_add()"]); later.restart() }
    function removeDesktop(k) { Quickshell.execDetached(["hyprctl", "repl", "return spaces_remove(" + k + ")"]); later.restart() }
    Timer { id: later; interval: 250; onTriggered: { Hyprland.refreshWorkspaces(); root.refresh() } }
    function missionControl() { Quickshell.execDetached(["sh", "-c", "$HOME/.config/hypr/scripts/overview.sh"]) }

    // offset of a monitor's desktops: 0 on the ASUS, link on the LG
    function offset(monName) { return monName === side ? link : 0 }

    function refresh() { linkCheck.running = true; spacesFile.reload() }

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
            // switching desktops (keyboard, Mission Control) closes an open dropdown, like clicking away
            if (ev.name === "workspacev2" && Ui.openId !== "") Ui.close()
        }
    }
    Component.onCompleted: refresh()
}
