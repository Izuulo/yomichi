// Plugins: turn each one on or off. Off plugins stay loaded but aren't searched (and their prefix and panel
// keywords stop working), so turning one back on is instant. Settings itself can't be turned off.
import QtQuick

FocusScope {
    id: tab
    property var face: null
    readonly property var c: face ? face.c : ({})
    readonly property string font: face ? face.font : ""
    readonly property var list: face && face.api ? face.api.manifests.filter(m => m.id !== "settings") : []
    readonly property var off: face && face.settings ? face.settings.plugins.disabled : []
    property int current: 0

    function flip(i) {
        if (i < 0 || i >= list.length) return
        const id = list[i].id
        const next = off.filter(x => x !== id)
        if (next.length === off.length) next.push(id)
        face.set("plugins.disabled", next)
    }
    Keys.onPressed: event => {
        const k = event.key, n = list.length
        if (!n) return
        if (k === Qt.Key_Down || (k === Qt.Key_Tab && !event.modifiers)) current = (current + 1) % n
        else if (k === Qt.Key_Up) current = (current + n - 1) % n
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space || k === Qt.Key_Left || k === Qt.Key_Right) flip(current)
        else return
        event.accepted = true
    }

    ListView {
        id: lv
        anchors.fill: parent
        spacing: 6
        clip: true
        boundsBehavior: Flickable.StopAtBounds   // stop dead at the ends, no overscroll bounce
        model: tab.list
        currentIndex: tab.current
        highlightMoveDuration: 0
        delegate: SettingRow {
            required property var modelData
            required property int index
            width: lv.width; c: tab.c; font: tab.font
            on: index === tab.current
            label: modelData.name
            note: [modelData.section !== modelData.name ? modelData.section : "",
                   modelData.prefix ? "prefix  " + modelData.prefix : "",
                   modelData.face ? "panel" : ""].filter(x => x).join("   ·   ")
            onClicked: { tab.current = index; tab.flip(index) }
            Toggle { c: tab.c; checked: tab.off.indexOf(modelData.id) < 0; onToggled: { tab.current = index; tab.flip(index) } }
        }
    }
}
