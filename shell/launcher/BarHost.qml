// Loads a plugin's Bar.qml around the search field while its prefix is typed (plugin.json "bar": true).
// The bar item says how much room it wants: `leftW` and `rightW` (px beside the text field) and `wantH` (bar height,
// at least the normal 56). It paints those areas itself; Panel widens and SearchBar insets the field to make room.
// Only Spotlight's own monitor loads it (like FaceHost), so the plugin's timers and animations run once.
import QtQuick

Item {
    id: host
    required property var sp
    required property var api
    property bool active: true
    readonly property var item: loader.item
    readonly property int leftW: item && item.leftW ? item.leftW : 0
    readonly property int rightW: item && item.rightW ? item.rightW : 0
    readonly property int wantH: item && item.wantH ? item.wantH : 0

    Loader {
        id: loader
        anchors.fill: parent
        property string want: host.active && host.sp.prefixBar ? host.sp.barUrl(host.sp.prefixBar) : ""
        onWantChanged: want ? setSource(want, { api: host.api }) : setSource("")
    }
}
