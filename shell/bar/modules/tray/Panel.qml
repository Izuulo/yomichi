// Tray dropdown: `arg` is a tray item id (its menu) or "*" (the icons hidden in Settings, click = open, right click = menu).
import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import qs.services
import qs.core

Item {
    id: root
    property string screenName: ""
    property string arg: ""
    readonly property var item: SystemTray.items.values.find(i => i.id === arg) || null
    readonly property var hidden: SystemTray.items.values.filter(i => Config.settings.trayHidden.indexOf(i.id) >= 0)
    implicitWidth: arg === "*" ? Math.max(200, grid.implicitWidth + 8) : 300
    implicitHeight: col.implicitHeight

    Column {
        id: col
        width: parent.width
        spacing: 4
        Header {
            width: parent.width
            implicitHeight: 34
            title: root.arg === "*" ? "Hidden icons" : root.item ? (root.item.tooltipTitle || root.item.title || root.item.id) : ""
        }
        TrayMenu { width: parent.width; visible: root.arg !== "*" && !!root.item; menu: root.item && root.item.hasMenu ? root.item.menu : null }
        Rectangle { visible: root.arg !== "*" && !!root.item; width: parent.width; height: 9; color: "transparent"
            Rectangle { anchors.centerIn: parent; width: parent.width - 16; height: 1; color: Qt.alpha(Config.colors.outline, 0.25) } }
        // per-icon: tuck it behind the ⌃ overflow, or bring it back
        ListRow {
            visible: root.arg !== "*" && !!root.item
            width: parent.width; implicitHeight: 32
            readonly property bool isHidden: !!root.item && Config.settings.trayHidden.indexOf(root.item.id) >= 0
            glyph: isHidden ? 0xF0208 : 0xF0209
            title: isHidden ? "Show in bar" : "Hide icon"
            onClicked: {
                const id = root.item.id
                Config.set("trayHidden", isHidden ? Config.settings.trayHidden.filter(x => x !== id) : Config.settings.trayHidden.concat([id]))
                Ui.close()
            }
        }
        Grid {
            id: grid
            visible: root.arg === "*"
            columns: 6
            spacing: 6
            Repeater {
                model: root.hidden
                Rectangle {
                    id: cell
                    required property var modelData
                    width: 38; height: 38; radius: 10
                    color: cm.containsMouse ? Qt.alpha(Config.colors.surface_container_high, 0.9) : "transparent"
                    IconImage { anchors.centerIn: parent; implicitSize: 20; source: cell.modelData.icon }
                    MouseArea {
                        id: cm
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: ev => {
                            if (ev.button === Qt.RightButton || cell.modelData.onlyMenu) Ui.open("tray", root.screenName, Ui.anchorX, Ui.anchorW, cell.modelData.id)
                            else { cell.modelData.activate(); Ui.close() }
                        }
                    }
                }
            }
        }
        Label { visible: root.arg === "*" && root.hidden.length === 0; x: 6; text: "Nothing hidden"; size: 11; font.weight: Font.Normal; color: Config.colors.on_surface_variant }
    }
}
