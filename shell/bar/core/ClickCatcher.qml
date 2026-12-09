// A clear full-screen layer on every monitor that doesn't hold the open dropdown: a click there (on any window)
// closes the dropdown, the same as a click outside the card on its own monitor (Dropdown.qml's catcher).
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

PanelWindow {
    required property var modelData
    screen: modelData
    visible: !Config.dev && Ui.openId !== "" && Ui.screen !== (modelData?.name ?? "")
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "menubar-catch"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: Ui.close(); onWheel: {} }
}
