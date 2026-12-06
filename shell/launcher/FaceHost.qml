// Loads the open face (plugins/<id>/Face.qml) under the bar. Esc that the face doesn't take closes it.
// Every monitor has a window with a FaceHost, but only the one on Spotlight's screen loads the face: a face
// can start work as it loads (Lumen asks its question), and one copy per monitor would do it once per monitor.
import QtQuick
import "lib/keys.js" as Kb

FocusScope {
    id: host
    required property var sp
    required property var api
    property bool active: true              // false on the monitors Spotlight isn't on
    implicitWidth: loader.item ? loader.item.implicitWidth : 0
    implicitHeight: loader.item ? loader.item.implicitHeight : 0

    Loader {
        id: loader
        anchors.fill: parent
        focus: true
        property string want: host.active && host.sp.face ? host.sp.faceUrl(host.sp.face) : ""
        property var mine: null
        onWantChanged: want ? setSource(want, host.sp.faceArg !== "" ? { api: host.api, arg: host.sp.faceArg } : { api: host.api }) : setSource("")
        // A face that uses the bar as its search box (barHint) leaves the keyboard in the bar, so typing works at once.
        onLoaded: if (item.barHint === undefined) item.forceActiveFocus()
        // Clear faceItem only if it's still this host's face, so unloading here can't drop another monitor's.
        onItemChanged: {
            if (item) host.sp.faceItem = item
            else if (host.sp.faceItem === mine) host.sp.faceItem = null
            mine = item
        }
    }
    // Keys the face didn't take: the guide key, and Esc (closes the guide first, then the face).
    Keys.onPressed: event => {
        if (Kb.matches(host.sp.settings.keybinds.app.guide, event)) host.sp.toggleGuide()
        else if (event.key === Qt.Key_Escape) { if (host.sp.guide) host.sp.guide = false; else host.sp.closeFace() }
        else return
        event.accepted = true
    }
}
