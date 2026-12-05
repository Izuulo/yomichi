// Loads the open face (plugins/<id>/Face.qml) under the bar. Esc that the face doesn't take closes it.
import QtQuick

FocusScope {
    id: host
    required property var sp
    required property var api
    implicitWidth: loader.item ? loader.item.implicitWidth : 0
    implicitHeight: loader.item ? loader.item.implicitHeight : 0

    Loader {
        id: loader
        anchors.fill: parent
        focus: true
        property string want: host.sp.face ? host.sp.faceUrl(host.sp.face) : ""
        onWantChanged: want ? setSource(want, host.sp.faceArg !== "" ? { api: host.api, arg: host.sp.faceArg } : { api: host.api }) : setSource("")
        onLoaded: item.forceActiveFocus()
        onItemChanged: host.sp.faceItem = item
    }
    Keys.onEscapePressed: host.sp.closeFace()
}
