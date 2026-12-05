// The bar on one monitor: two groups of pills (left / right), each pill loaded from modules/<id>/Pill.qml.
// The order and what's shown come from Config.settings (left / right, or lgModules on the LG).
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

PanelWindow {
    id: bar
    required property var modelData
    screen: modelData
    readonly property string screenName: modelData.name
    readonly property bool isMain: screenName === Hypr.main
    readonly property var leftIds: isMain ? Config.settings.left : Config.settings.lgModules.filter(id => Config.settings.left.indexOf(id) >= 0 || ["workspaces"].indexOf(id) >= 0)
    readonly property var rightIds: isMain ? Config.settings.right : Config.settings.lgModules.filter(id => leftIds.indexOf(id) < 0)

    color: "transparent"
    anchors { top: true; left: true; right: true }
    implicitHeight: Config.barHeight
    exclusiveZone: Config.dev ? 0 : Config.barHeight
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: Config.dev ? "menubar-dev" : "menubar"

    component Group: Row {
        id: g
        property var ids: []
        spacing: 6
        y: 6
        Repeater {
            model: g.ids
            Loader {
                required property string modelData
                Component.onCompleted: setSource(Qt.resolvedUrl("../modules/" + modelData + "/Pill.qml"),
                                                 { moduleId: modelData, screenName: bar.screenName })
                visible: status === Loader.Ready && !!item && item.shown
            }
        }
    }
    Group { id: left; x: 11; ids: bar.leftIds }
    Group { id: right; anchors.right: parent.right; anchors.rightMargin: 11; ids: bar.rightIds }
}
