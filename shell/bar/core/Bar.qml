// The bar on one monitor: two groups of pills (left / right), each pill loaded from modules/<id>/Pill.qml.
// The order and what's shown come from Config.bars[<this monitor>] (settings.json "bars").
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

PanelWindow {
    id: bar
    required property var modelData
    screen: modelData
    readonly property string screenName: modelData.name
    readonly property var layout: Config.bars[screenName] || ({ left: [], right: [] })
    readonly property var leftIds: layout.left
    readonly property var rightIds: layout.right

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
