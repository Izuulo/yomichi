import QtQuick
import ".."
import "../services"

// Body of the "Audio" side panel: global mute + volume for video / Wallpaper Engine wallpapers.
Column {
  id: ap

  property var colors
  spacing: 12

  readonly property bool muted: Config.wallpaperMute
  property int _vol: Config.wallpaperVolume

  function setMuted(m) {
    Config.saveKey("wallpaperMute", m)
    DaemonClient.setAudio(m, null, null, function() { DaemonClient.refreshAudioState() })
  }
  function setVolume(v) {
    v = Math.round(Math.max(0, Math.min(100, v)))
    if (v === Config.wallpaperVolume) return
    _vol = v
    _saveTimer.restart()
  }
  Timer {
    id: _saveTimer
    interval: 150
    onTriggered: {
      Config.saveKey("wallpaperVolume", ap._vol)
      DaemonClient.setAudio(null, ap._vol, null)
    }
  }
  Component.onCompleted: DaemonClient.refreshAudioState()

  Text {
    width: parent.width
    wrapMode: Text.WordWrap
    text: DaemonClient.audioCapableCount > 0
      ? DaemonClient.audioCapableCount + (DaemonClient.audioCapableCount === 1 ? " output is" : " outputs are") + " showing a video or Wallpaper Engine wallpaper."
      : "No video or Wallpaper Engine wallpaper is playing right now. These settings apply the next time one is."
    font.family: ap.colors ? ap.colors.font : "monospace"
    font.pixelSize: 12
    lineHeight: 1.2
    color: ap.colors ? ap.colors.alpha(ap.colors.surfaceText, 0.65) : "#aaa"
  }

  Chip {
    colors: ap.colors
    icon: ap.muted ? "\u{f075f}" : "\u{f057e}"
    text: ap.muted ? "Muted" : "Sound on"
    checked: !ap.muted
    onClicked: ap.setMuted(!ap.muted)
  }

  SectionLabel { colors: ap.colors; text: "Volume  " + ap._vol + "%" }

  // slider
  Item {
    id: slider
    width: parent.width
    height: 28
    opacity: ap.muted ? 0.45 : 1
    readonly property real frac: ap._vol / 100
    Rectangle {
      id: track
      anchors.verticalCenter: parent.verticalCenter
      width: parent.width; height: 6; radius: 3
      color: ap.colors ? ap.colors.alpha(ap.colors.surfaceText, 0.12) : "#333"
      Rectangle {
        width: Math.max(height, parent.width * slider.frac); height: parent.height; radius: 3
        color: ap.colors ? ap.colors.primary : "#f2f2f2"
      }
    }
    Rectangle {
      x: (slider.width - width) * slider.frac
      anchors.verticalCenter: parent.verticalCenter
      width: 18; height: 18; radius: 9
      color: ap.colors ? ap.colors.primary : "#f2f2f2"
      border.width: 3
      border.color: ap.colors ? ap.colors.surfaceContainer : "#201f21"
    }
    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      function _set(mx) { ap.setVolume(100 * Math.max(0, Math.min(1, mx / slider.width))) }
      onPressed: function(m) { _set(m.x) }
      onPositionChanged: function(m) { if (pressed) _set(m.x) }
      onWheel: function(w) { ap.setVolume(ap._vol + (w.angleDelta.y > 0 ? 5 : -5)) }
    }
  }
}
