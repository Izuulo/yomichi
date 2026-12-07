// Loads each plugin's Dock.qml (plugin.json "dock": true) as a strip at the foot of the panel while no face is open.
// A dock item says how tall it wants to be with `wantH`; 0 hides it (a plugin's own "pin" setting decides). Only
// Spotlight's own monitor loads them (like FaceHost), so their timers run once.
import QtQuick

Column {
    id: host
    required property var sp
    required property var api
    property bool active: true
    readonly property int wantH: {
        let h = 0
        for (let i = 0; i < docks.count; i++) { const it = docks.itemAt(i); if (it && it.item && it.item.wantH > 0) h += it.item.wantH }
        return h
    }
    Repeater {
        id: docks
        model: host.active ? host.sp.manifests.filter(m => m.dock && host.sp.enabled(m.id)) : []
        Loader {
            required property var modelData
            width: host.width
            height: item && item.wantH > 0 ? item.wantH : 0
            visible: height > 0
            Component.onCompleted: setSource("file://" + modelData.dir + "/Dock.qml", { api: host.api })
        }
    }
}
