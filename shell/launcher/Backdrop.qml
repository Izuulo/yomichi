// Dims (and, with the Hyprland rule in the README, blurs) the screen behind Spotlight.
// Its own layer surface, below the panel's: the panel's surface has a blur rule with ignore_alpha 0.3, so a dim
// painted there would blur the whole screen whenever it was darker than 0.3. The namespace is fixed per surface
// (shell.qml makes one Variants per namespace), since a mapped layer surface can't change it.
// It takes no input: clicks go through to the panel's window, whose click-outside closes Spotlight.
import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: bd
    required property var sp
    required property string screenName
    required property string ns
    readonly property var look: sp.settings.appearance
    readonly property bool shown: sp.open && screenName === sp.screenName
    property real p: shown ? 1 : 0
    // Quick, so the whole screen darkens at once with the panel instead of trailing it.
    Behavior on p { NumberAnimation { duration: bd.shown ? 81 : 72; easing.type: Easing.OutQuad } }

    visible: shown || p > 0.001
    // With blur on and no dim, a near-invisible fill still gives Hyprland a surface to blur.
    color: Qt.rgba(0, 0, 0, Math.max(look.dim, look.blur ? 0.01 : 0) * p)
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: ns
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
}
