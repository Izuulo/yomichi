// The dropdown under a pill. One per bar. It shows modules/<id>/Panel.qml for the open module (Ui.openId), slides
// and resizes when another pill is clicked, and closes on a click outside, Esc, or the same pill.
// The window covers the screen below the bar while open (see the mask).
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services

PanelWindow {
    id: win
    required property var modelData
    required property var barWindow
    screen: modelData
    readonly property string screenName: modelData?.name ?? ""   // ?.: the screen object goes first on unplug
    readonly property bool shown: Ui.openId !== "" && Ui.screen === screenName
    property string current: ""
    property string currentArg: ""

    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    visible: shown || closing.running
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: Config.dev ? "menubar-dev-drop" : "menubar-drop"
    WlrLayershell.keyboardFocus: shown && !Config.dev ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // While open, the window takes clicks everywhere except the bar strip: the card works as usual, a click anywhere
    // else closes it (and is eaten, like Plasma's popups), and the bar stays live so another pill moves the dropdown.
    // (A HyprlandFocusGrab closed it on clicks inside the card too.)
    readonly property real barBottom: Config.dev ? Config.barHeight * 2 : Config.barHeight
    mask: Region {
        x: 0; y: 0; width: win.width; height: win.height
        Region { x: 0; y: 0; width: win.width; height: win.barBottom; intersection: Intersection.Subtract }
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: Ui.close()
        onWheel: {}
    }

    onShownChanged: {
        if (shown) { closing.stop(); load(); card.opacity = 0; card.grow = 0; opening.restart() }
        else closing.restart()
    }
    Connections {
        target: Ui
        function onOpenIdChanged() { if (win.shown) win.load() }
        function onArgChanged() { if (win.shown) win.load() }
    }
    function load() {
        if (current === Ui.openId && currentArg === Ui.arg && panel.item) return
        current = Ui.openId
        currentArg = Ui.arg
        panel.setSource(Qt.resolvedUrl("../modules/" + current + "/Panel.qml"), { screenName: screenName, arg: currentArg })
    }

    ParallelAnimation {
        id: opening
        NumberAnimation { target: card; property: "opacity"; to: 1; duration: 120; easing.type: Easing.OutCubic }
        NumberAnimation { target: card; property: "grow"; to: 1; duration: 240; easing.type: Easing.OutQuart }
    }
    SequentialAnimation {
        id: closing
        ParallelAnimation {
            NumberAnimation { target: card; property: "opacity"; to: 0; duration: 110; easing.type: Easing.InCubic }
            NumberAnimation { target: card; property: "grow"; to: 0; duration: 140; easing.type: Easing.InCubic }
        }
        ScriptAction { script: { panel.source = ""; win.current = "" } }
    }

    readonly property real wantW: panel.item ? Math.max(200, panel.item.implicitWidth) + 32 : 300
    readonly property real wantH: panel.item ? panel.item.implicitHeight + 32 : 100
    Rectangle {
        id: card
        // 0..1 while opening/closing: the card unfolds downward out of the bar, from the pill it belongs to
        property real grow: 1
        readonly property real targetX: Math.max(8, Math.min(win.width - win.wantW - 8, Ui.anchorX + Ui.anchorW / 2 - win.wantW / 2))
        x: targetX
        y: Config.barHeight + 6
        transform: Scale {
            origin.x: Math.max(0, Math.min(card.width, Ui.anchorX + Ui.anchorW / 2 - card.x))
            origin.y: 0
            xScale: 0.92 + 0.08 * card.grow
            yScale: 0.15 + 0.85 * card.grow
        }
        width: win.wantW
        height: Math.min(win.wantH, win.height - y - 12)
        radius: 24
        color: Qt.alpha(Config.colors.surface, 0.40)   // glass like Spotlight's backdrop (35% dim + blur); stays above the blur rule's ignore_alpha 0.3
        border.width: 1
        border.color: Qt.alpha(Config.colors.on_surface, 0.12)
        clip: true
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }   // clicks on the card's empty space stay in it
        Behavior on x { enabled: win.shown && card.opacity > 0.9; NumberAnimation { duration: 220; easing.type: Easing.OutQuart } }
        Behavior on width { enabled: win.shown && card.opacity > 0.9; NumberAnimation { duration: 220; easing.type: Easing.OutQuart } }
        Behavior on height { enabled: win.shown && card.opacity > 0.9; NumberAnimation { duration: 220; easing.type: Easing.OutQuart } }

        FocusScope {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: Ui.close()
            Loader {
                id: panel
                x: 16; y: 16
                width: card.width - 24
                height: card.height - 24
                focus: true
            }
        }
    }
}
