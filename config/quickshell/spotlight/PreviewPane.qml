// Right-hand preview of the selected result: the plugin's Preview.qml, or DefaultPreview.
import QtQuick

Item {
    id: pane
    clip: true
    required property var sp
    required property var api
    readonly property var entry: sp.selectedItem
    readonly property string src: entry ? sp.previewUrl(entry.plugin) : ""

    Rectangle { width: 1; height: parent.height; color: Qt.alpha(pane.api.colors.outline, 0.25) }

    Loader {
        id: custom
        anchors { fill: parent; margins: 20 }
        property string want: pane.src
        onWantChanged: want ? setSource(want, { entry: pane.entry, api: pane.api }) : setSource("")
    }
    onEntryChanged: if (custom.item) custom.item.entry = entry

    DefaultPreview {
        anchors { fill: parent; margins: 20 }
        visible: pane.src === ""
        entry: pane.entry
        api: pane.api
    }
}
