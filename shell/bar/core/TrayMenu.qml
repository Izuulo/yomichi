// A tray app's menu (DBusMenu) drawn in the bar's style. Submenus unfold inline (indented) instead of flying out.
// Check boxes and radio items show their state; clicking a normal entry runs it and closes the dropdown.
import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.services

Column {
    id: tm
    property var menu: null
    property int depth: 0
    spacing: 1
    QsMenuOpener { id: opener; menu: tm.menu }
    Repeater {
        model: opener.children
        Column {
            id: entry
            required property var modelData
            width: tm.width
            property bool expanded: false
            Rectangle {
                visible: entry.modelData.isSeparator
                width: parent.width; height: 9; color: "transparent"
                Rectangle { anchors.centerIn: parent; width: parent.width - 16; height: 1; color: Qt.alpha(Config.colors.outline, 0.25) }
            }
            ListRow {
                visible: !entry.modelData.isSeparator
                width: parent.width
                implicitHeight: 32
                opacity: entry.modelData.enabled ? 1 : 0.45
                clickable: entry.modelData.enabled
                glyph: entry.modelData.buttonType === QsMenuButtonType.CheckBox ? (entry.modelData.checkState === Qt.Checked ? 0xF0132 : 0xF0131)
                     : entry.modelData.buttonType === QsMenuButtonType.RadioButton ? (entry.modelData.checkState === Qt.Checked ? 0xF043E : 0xF043D)
                     : 0
                icon: entry.modelData.icon || ""
                title: entry.modelData.text.replace(/&(?!&)/g, "")
                x: tm.depth * 14
                onClicked: {
                    if (entry.modelData.hasChildren) { entry.expanded = !entry.expanded; return }
                    entry.modelData.triggered()
                    Ui.close()
                }
                Label { visible: entry.modelData.hasChildren; text: String.fromCodePoint(entry.expanded ? 0xF0140 : 0xF0142); size: 13; color: Config.colors.on_surface_variant }
            }
            Loader {
                active: entry.expanded
                width: parent.width
                source: Qt.resolvedUrl("TrayMenu.qml")
                onLoaded: { item.menu = entry.modelData; item.depth = tm.depth + 1; item.width = Qt.binding(() => width) }
            }
        }
    }
}
