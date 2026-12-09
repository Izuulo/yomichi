// Spotlight search: one search bar that results, previews and plugin "faces" unfold out of.
// Daemon: `qs -c spotlight -d -n` (hyprland.lua). Toggle: ~/.config/hypr/scripts/spotlight.sh
// IPC: qs -c spotlight ipc call spotlight toggle | show | hide | face <id> | faceWith <id> <arg> | back | setText <text> | dump
//      | guide (toggle the guide) | guideDump
// The engine (state, search, plugins, api) is core/Engine.qml; Caelestia's shell hosts the same one.
// Testing without taking keyboard focus: SPOTLIGHT_NOFOCUS=1. Plugins: plugins/<id>/, see README.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "core"

ShellRoot {
    Engine {
        id: root
        dir: Quickshell.shellDir
    }

    IpcHandler {
        target: "spotlight"
        function toggle(): void { if (root.open) root.hide(); else root.show() }
        function show(): void { root.show() }
        function hide(): void { root.hide() }
        function face(id: string): void { root.openFace(id) }
        function faceWith(id: string, arg: string): void { root.openFace(id, arg) }
        function back(): void { root.closeFace() }          // the back arrow
        function setText(text: string): void { root.text = text }
        function open(text: string): void { if (!root.open) root.show(); root.closeFace(); root.text = text }   // closeFace first: it restores its own text
        function guide(): void { root.toggleGuide() }
        function guideDump(): string {
            return JSON.stringify({ guide: root.guide, unreadable: root.hyprUnreadable, groups: root.guideGroups })
        }
        function dump(): string {
            const v = root.view
            return JSON.stringify({
                open: root.open, screen: root.screenName, look: root.settings.appearance,
                shortcuts: root.settings.shortcuts.length, keys: root.settings.keybinds, disabled: root.settings.plugins.disabled, face: root.face, selected: root.selected, hint: root.prefixHint,
                rows: v.rows.map(r => r.kind === "header" ? "# " + r.title : v.items[r.index].title)
            })
        }
    }

    // The backdrop: blur on -> the "backdrop" namespace (blurred by the Hyprland rule), else a plain dim, else none.
    Variants {
        model: root.settings.appearance.blur ? Quickshell.screens : []
        Backdrop {
            required property var modelData
            screen: modelData
            screenName: modelData?.name ?? ""
            sp: root
            ns: "quickshell-spotlight-backdrop"
        }
    }
    Variants {
        model: !root.settings.appearance.blur && root.settings.appearance.dim > 0 ? Quickshell.screens : []
        Backdrop {
            required property var modelData
            screen: modelData
            screenName: modelData?.name ?? ""
            sp: root
            ns: "quickshell-spotlight-dim"
        }
    }

    Variants {
        model: Quickshell.screens
        SpotlightWindow {
            required property var modelData
            screen: modelData
            screenName: modelData?.name ?? ""
            sp: root
            api: root.api
        }
    }
}
