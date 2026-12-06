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
        onSpotlightScreen: win.screenName === win.sp.screenName
        x: Math.round((win.width - width) / 2)
        // "center": the bar sits mid-screen and results unfold below it, so it doesn't jump as they arrive.
        y: win.sp.settings.appearance.position === "center" ? Math.round((win.height - panel.barH) / 2)
                                                            : Math.round(win.height * 0.22)
        opacity: win.p
        scale: 0.96 + 0.04 * win.p
        transformOrigin: Item.Top
    }

    // While Spotlight opens, a parked pointer is hidden and ignored: Qt sends hover events when results slide under
    // a cursor that hasn't moved, which would select the row under it (so typing "gh" + Enter opened that row).
    // This layer sits over everything, takes hover and clicks, and gets out of the way once the pointer really
    // moves (a few px from where it was) or the wheel turns. A click before then only wakes the pointer.
    property bool pointerLive: false
    property point pointerFrom: Qt.point(-1, -1)
    onShownChanged: if (shown) { pointerLive = false; pointerFrom = Qt.point(-1, -1) }
    MouseArea {
        anchors.fill: parent
        visible: win.shown && !win.pointerLive
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        cursorShape: Qt.BlankCursor
        onPositionChanged: m => {
            if (win.pointerFrom.x < 0) { win.pointerFrom = Qt.point(m.x, m.y); return }
            if (Math.abs(m.x - win.pointerFrom.x) + Math.abs(m.y - win.pointerFrom.y) > 4) win.pointerLive = true
        }
        onPressed: win.pointerLive = true
        onWheel: w => { win.pointerLive = true; w.accepted = false }
    }
}
