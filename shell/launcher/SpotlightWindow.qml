// One monitor's overlay: a transparent full-screen layer (click outside the panel = close) holding the Panel.
import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: win
    required property var sp
    required property var api
    required property string screenName   // from the Variants model, NOT `screen`: reading `screen` here loops with `visible`
    readonly property bool shown: sp.open && screenName === sp.screenName
    property real p: shown ? 1 : 0
    Behavior on p { NumberAnimation { duration: win.shown ? 180 : 120; easing.type: Easing.OutCubic } }

    visible: shown || p > 0.001
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-spotlight"
    WlrLayershell.keyboardFocus: shown && !sp.noFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    MouseArea { anchors.fill: parent; onClicked: win.sp.hide() }

    Panel {
        id: panel
        sp: win.sp
        api: win.api
        x: Math.round((win.width - width) / 2)
        // "center": the bar sits mid-screen and results unfold below it, so it doesn't jump as they arrive.
        y: win.sp.settings.appearance.position === "center" ? Math.round((win.height - panel.barH) / 2)
                                                            : Math.round(win.height * 0.22)
        opacity: win.p
        scale: 0.96 + 0.04 * win.p
        transformOrigin: Item.Top
    }
}
