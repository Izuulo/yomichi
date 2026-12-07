import QtQuick
import "../services"

// Full-screen wallpaper preview. Crossfades between two images when `item` changes.
// Static wallpapers load the original file (downscaled to the screen); video / WE use
// their cached thumbnail.
Item {
  id: bd

  property var colors
  property var item: null          // { type, path, thumb } or null
  property string fallbackPath: "" // shown while nothing is selected (current wallpaper)
  property real tint: 0.28
  property bool solid: true        // false: no base fill, so the real desktop shows until an image loads

  readonly property string _src: {
    if (item) {
      if (item.type === "static" && item.path) return ImageService.fileUrl(item.path)
      if (item.thumb) return ImageService.fileUrl(item.thumb)
    }
    return fallbackPath ? ImageService.fileUrl(fallbackPath) : ""
  }

  property bool _useA: true
  on_SrcChanged: {
    if (!_src) return
    if (_useA) { b.source = _src } else { a.source = _src }
    _useA = !_useA
  }
  Component.onCompleted: a.source = _src

  Rectangle { visible: bd.solid; anchors.fill: parent; color: bd.colors ? bd.colors.surface : "#131315" }

  Image {
    id: a
    anchors.fill: parent
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
    cache: false
    sourceSize.width: bd.width
    sourceSize.height: bd.height
    opacity: (bd._useA && status === Image.Ready) ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
  }
  Image {
    id: b
    anchors.fill: parent
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
    cache: false
    sourceSize.width: bd.width
    sourceSize.height: bd.height
    opacity: (!bd._useA && status === Image.Ready) ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
  }

  Rectangle {
    anchors.fill: parent
    color: bd.colors ? bd.colors.surface : "#131315"
    opacity: bd.tint
  }
}
