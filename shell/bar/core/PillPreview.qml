// One live pill for the edit panel's module list: the module's real Pill.qml (preview: true, so it isn't registered and
// IPC / dropdowns keep the real pill), a gray chip with glyph and name while the module has nothing to show, or a drawn
// spacer / stretch / separator. It is disabled rather than covered by a MouseArea: a disabled item takes no input, so
// a press falls through to the list row behind the preview (which starts drags) and the pill never reacts.
import QtQuick
import qs.services
import "../lib/modules.js" as Modules

Item {
    id: pv
    required property string moduleId
    required property string mon
    readonly property var mod: Modules.byId(moduleId)
    readonly property bool isExtra: !!Modules.extra(moduleId)
    readonly property bool live: !!loader.item && loader.item.shown
    implicitWidth: isExtra ? 48 : live ? loader.item.width : chip.implicitWidth
    implicitHeight: 28
    Loader {
        id: loader
        active: !pv.isExtra
        anchors.verticalCenter: parent.verticalCenter
        visible: pv.live
        Component.onCompleted: if (!pv.isExtra) setSource(Qt.resolvedUrl("../modules/" + pv.moduleId + "/Pill.qml"),
                                                          { moduleId: pv.moduleId, screenName: pv.mon, preview: true })
    }
    Binding { target: loader.item; property: "enabled"; value: false; when: !!loader.item }
    Rectangle {
        id: chip
        visible: !pv.isExtra && !pv.live
        anchors.verticalCenter: parent.verticalCenter
        height: 28; radius: 10
        implicitWidth: chipRow.implicitWidth + 24; width: implicitWidth
        color: Qt.alpha(Config.colors.on_surface, 0.12)
        Row { id: chipRow; anchors.centerIn: parent; spacing: 6
            Label { visible: !!pv.mod && !!pv.mod.glyph; text: pv.mod && pv.mod.glyph ? String.fromCodePoint(pv.mod.glyph) : "" }
            Label { text: pv.mod ? pv.mod.name : pv.moduleId; size: 12 } }
    }
    // spacer: an outlined gap marker, stretch: a double arrow, separator: a hairline
    Rectangle { visible: pv.moduleId === "spacer"; anchors.centerIn: parent; width: 16; height: 18; radius: 4; color: "transparent"; border.width: 1; border.color: Qt.alpha(Config.colors.on_surface, 0.35) }
    Label { visible: pv.moduleId === "stretch"; anchors.centerIn: parent; text: String.fromCodePoint(0xF0E73); size: 16; color: Config.colors.on_surface_variant }
    Rectangle { visible: pv.moduleId === "separator"; anchors.centerIn: parent; width: 1; height: 16; color: Qt.alpha(Config.colors.on_surface, 0.35) }
}
