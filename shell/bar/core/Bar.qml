// The bar on one monitor: two groups of pills (left / right), each pill loaded from modules/<id>/Pill.qml,
// plus spacers, flexible spacers and separators wherever settings put them.
// The order and what's shown come from Config.bars[<this monitor>] (settings.json "bars").
import QtQuick
import QtQuick.Layouts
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
    // with flexible spacers on the bar they own the free space (KDE-style); without, it all sits in the middle
    readonly property bool hasStretch: leftIds.indexOf("stretch") >= 0 || rightIds.indexOf("stretch") >= 0

    color: "transparent"
    anchors { top: true; left: true; right: true }
    implicitHeight: Config.barHeight
    exclusiveZone: Config.dev ? 0 : Config.barHeight
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: Config.dev ? "menubar-dev" : "menubar"

    // One slot: a module's pill, or a spacer / flexible spacer / separator (Modules.EXTRAS).
    component Slot: Loader {
        id: slot
        required property string modelData
        readonly property bool isExtra: modelData === "spacer" || modelData === "stretch" || modelData === "separator"
        Layout.alignment: Qt.AlignVCenter
        Layout.fillWidth: modelData === "stretch"
        // follow the pill's own (animated) width rather than letting the layout resize it
        Layout.preferredWidth: modelData === "stretch" ? 0 : item ? item.width : 0
        sourceComponent: modelData === "spacer" ? spacerC : modelData === "separator" ? sepC : modelData === "stretch" ? stretchC : null
        Component.onCompleted: if (!isExtra) setSource(Qt.resolvedUrl("../modules/" + modelData + "/Pill.qml"),
                                                       { moduleId: modelData, screenName: bar.screenName })
        visible: status === Loader.Ready && !!item && (isExtra || item.shown)
    }
    Component { id: spacerC; Item { width: 16; height: 28 } }
    Component { id: stretchC; Item { width: 0; height: 28 } }
    // a separator is a sliver of pill (same dark base and outline), so it shows on light wallpapers too
    Component { id: sepC; Item { width: 4; height: 28; Rectangle { anchors.centerIn: parent; width: 4; height: 18; radius: 2
                color: Qt.alpha(Config.colors.surface, 0.62); border.width: 1; border.color: Qt.alpha(Config.colors.primary, 0.45) } } }

    // left slots, the middle, right slots
    RowLayout {
        anchors { left: parent.left; right: parent.right; leftMargin: 11; rightMargin: 11 }
        y: 6
        height: 28
        spacing: 6
        Repeater { model: bar.leftIds; Slot {} }
        Item { Layout.fillWidth: !bar.hasStretch; Layout.preferredWidth: 0 }
        Repeater { model: bar.rightIds; Slot {} }
    }
}
