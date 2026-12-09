// Tray icons (16 px). Left click = the app's own action (show its window); right click = its menu, in a dropdown.
// Icons hidden in Settings sit behind ⌃, which opens a dropdown with them.
import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import qs.services
import qs.core

Pill {
    id: p
    panel: false
    padL: 10; padR: 10
    readonly property var items: SystemTray.items.values
    readonly property var visibleItems: items.filter(i => Config.settings.trayHidden.indexOf(i.id) < 0)
    readonly property bool hasHidden: visibleItems.length < items.length
    shown: items.length > 0

    function menuFor(item, icon) {
        const pt = icon.mapToItem(null, 0, 0)
        Ui.toggle("tray", p.screenName, pt.x, icon.width * Config.barScale, item.id)
    }

    Row {
        spacing: 10
        Item {
            visible: p.hasHidden
            width: visible ? 16 : 0; height: 28
            Label {
                anchors.centerIn: parent
                text: String.fromCodePoint(0xF0143)
                color: Ui.isOpen("tray", p.screenName) && Ui.arg === "*" ? Config.colors.primary : Config.colors.on_surface_variant
            }
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: { const pt = parent.mapToItem(null, 0, 0); Ui.toggle("tray", p.screenName, pt.x, 16 * Config.barScale, "*") }
            }
        }
        Repeater {
            model: p.visibleItems
            Item {
                id: ic
                required property var modelData
                width: 16; height: 28
                IconImage {
                    anchors.centerIn: parent
                    implicitSize: 16
                    source: ic.modelData.icon
                    scale: ma.containsMouse ? 1.15 : 1
                    Behavior on scale { Anim { kind: "spatialFast" } }
                }
                MouseArea {
                    id: ma
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ev => {
                        const it = ic.modelData
                        if (ev.button === Qt.MiddleButton) it.secondaryActivate()
                        else if (ev.button === Qt.RightButton || it.onlyMenu) { if (it.hasMenu) p.menuFor(it, ic) }
                        else it.activate()
                    }
                    onWheel: ev => ic.modelData.scroll(ev.angleDelta.y, false)
                }
            }
        }
    }
}
