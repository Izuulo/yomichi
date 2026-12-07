pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import ".."
import "../services"

// "Apply to which monitors" in the minimal style. Same API as wallpaper/MonitorPickerPopup:
// open(item), close(), signals accepted / cancelled / themeApplied.
//
// The monitors are drawn in their real arrangement (scaled down). Each tile shows what it
// would look like: the new wallpaper when selected, the current one when not.
// Keys: 1-9 toggle a monitor, A all/none, Enter apply, Esc cancel.
Item {
  id: ms

  property var colors
  property var wallpaperService: null
  signal accepted(var item, var outputs, var audioMap, var volumeMap)
  signal cancelled()
  signal themeApplied(string scheme, string mode, int colorIndex)

  property var _item: null
  property var _outs: []            // [{ name, x, y, w, h, selected, audio, volume, currentThumb }]
  property var _palettes: ({})
  property string _themeMode: Config.matugenMode
  property bool _open: false
  property var _restoreFocusTo: null

  readonly property var _schemes: [
    "scheme-tonal-spot", "scheme-vibrant", "scheme-expressive", "scheme-content", "scheme-fidelity",
    "scheme-fruit-salad", "scheme-rainbow", "scheme-neutral", "scheme-monochrome"
  ]
  readonly property bool _hasAudio: !!_item && (_item.type === "video" || _item.type === "we")
  readonly property bool _canApply: _outs.some(function(o) { return o.selected })
  readonly property string _newThumb: !_item ? ""
    : (_item.type === "static" && _item.path) ? ImageService.fileUrl(_item.path)
    : (_item.thumb ? ImageService.fileUrl(_item.thumb) : "")

  visible: opacity > 0.01
  opacity: _open ? 1 : 0
  Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
  focus: _open

  // ── helpers ──
  function _c(name, a, fb) { return colors ? colors.alpha(colors[name], a) : fb }
  function _schemeKey(s) { return s + "|" + Config.matugenColorIndex }

  function _thumbForEntry(entry) {
    if (!entry || !wallpaperService) return ""
    var path = entry.path || "", weId = entry.we_id || ""
    var data = wallpaperService._wallpaperData || []
    for (var i = 0; i < data.length; i++) {
      if (weId && data[i].weId === weId) return data[i].thumb || ""
      if (path && data[i].path === path) return data[i].thumb || ""
    }
    return ""
  }

  function _refreshThemes() {
    var mode = _themeMode
    _schemes.forEach(function(scheme) {
      DaemonClient.themePreview(scheme, mode, Config.matugenColorIndex, function(result, err) {
        if (ms._themeMode !== mode) return
        var copy = {}
        for (var k in ms._palettes) copy[k] = ms._palettes[k]
        copy[ms._schemeKey(scheme)] = (err || !result) ? { _missing: true } : result
        ms._palettes = copy
      })
    })
  }

  function _set(i, key, value) {
    var arr = _outs.slice()
    var o = Object.assign({}, arr[i])
    o[key] = value
    arr[i] = o
    _outs = arr
  }
  function _toggleAll() {
    var all = _outs.every(function(o) { return o.selected })
    _outs = _outs.map(function(o) { return Object.assign({}, o, { selected: !all }) })
  }

  function open(item) {
    _item = item
    var win = ms.Window ? ms.Window.window : null
    _restoreFocusTo = win ? win.activeFocusItem : null
    var screens = Quickshell.screens
    DaemonClient.outputs(function(result, error) {
      var state = (!error && result && result.outputs) ? result.outputs : {}
      var out = []
      for (var i = 0; i < screens.length; i++) {
        var s = screens[i]
        var th = ms._thumbForEntry(state[s.name] || state["*"] || null)
        out.push({
          name: s.name, x: s.x, y: s.y, w: s.width, h: s.height,
          selected: screens.length === 1,
          audio: !Config.wallpaperMute, volume: Config.wallpaperVolume,
          currentThumb: th ? ImageService.fileUrl(th) : ""
        })
      }
      ms._outs = out
      ms._themeMode = Config.matugenMode
      ms._palettes = ({})
      ms._refreshThemes()
      ms._open = true
      ms.forceActiveFocus()
    })
  }

  function close() {
    _open = false
    _item = null
    if (_restoreFocusTo) { _restoreFocusTo.forceActiveFocus(); _restoreFocusTo = null }
  }

  function _cancel() { cancelled(); close() }

  function _accept() {
    if (!_canApply) return
    var selected = [], audioMap = _hasAudio ? ({}) : null, volumeMap = _hasAudio ? ({}) : null
    _outs.forEach(function(o) {
      if (!o.selected) return
      selected.push(o.name)
      if (audioMap) audioMap[o.name] = !o.audio          // same meaning as MonitorPickerPopup (true = muted)
      if (volumeMap) volumeMap[o.name] = (typeof o.volume === "number") ? o.volume : 80
    })
    accepted(_item, selected, audioMap, volumeMap)
    close()
  }

  Keys.onPressed: function(e) {
    if (e.key === Qt.Key_Escape) { _cancel(); e.accepted = true }
    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { _accept(); e.accepted = true }
    else if (e.key === Qt.Key_A) { _toggleAll(); e.accepted = true }
    else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9) {
      var i = e.key - Qt.Key_1
      if (i < _outs.length) _set(i, "selected", !_outs[i].selected)
      e.accepted = true
    }
  }

  // ── dim + card ──
  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(0, 0, 0, 0.55)
    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.AllButtons
      onClicked: ms._cancel()
      onWheel: function(w) { w.accepted = true }
    }
  }

  Rectangle {
    id: card
    anchors.centerIn: parent
    width: body.width + 56
    height: body.height + 56
    radius: ms.colors ? ms.colors.radiusPanel : 18
    color: ms._c("surfaceContainer", 1, "#201f21")
    border.width: 1
    border.color: ms._c("outline", 0.22, "#38777777")
    scale: ms._open ? 1 : 0.96
    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: function(w) { w.accepted = true } }

    Column {
      id: body
      anchors.centerIn: parent
      width: 620
      spacing: 22

      // header
      Column {
        width: parent.width
        spacing: 4
        Text {
          text: "Apply to"
          font.family: ms.colors ? ms.colors.font : "sans-serif"
          font.pixelSize: 22; font.weight: Font.DemiBold
          color: ms._c("surfaceText", 1, "#ddd")
        }
        Text {
          width: parent.width
          elide: Text.ElideRight
          text: (ms._item ? ms._item.name : "") + (ms._outs.length > 1 ? "  ·  click a monitor, or press 1–" + ms._outs.length : "")
          font.family: ms.colors ? ms.colors.font : "sans-serif"
          font.pixelSize: 13
          color: ms._c("surfaceText", 0.55, "#999")
        }
      }

      // monitor layout
      Item {
        id: layout
        width: parent.width
        height: 230
        readonly property real minX: Math.min.apply(null, ms._outs.map(function(o) { return o.x }).concat([0]))
        readonly property real minY: Math.min.apply(null, ms._outs.map(function(o) { return o.y }).concat([0]))
        readonly property real spanW: Math.max(1, Math.max.apply(null, ms._outs.map(function(o) { return o.x + o.w }).concat([1])) - minX)
        readonly property real spanH: Math.max(1, Math.max.apply(null, ms._outs.map(function(o) { return o.y + o.h }).concat([1])) - minY)
        readonly property real k: Math.min(width / spanW, height / spanH)
        readonly property real ox: (width - spanW * k) / 2
        readonly property real oy: (height - spanH * k) / 2

        Repeater {
          model: ms._outs
          Item {
            id: tile
            required property var modelData
            required property int index
            readonly property bool sel: modelData.selected
            readonly property real gap: 5
            x: layout.ox + (modelData.x - layout.minX) * layout.k + gap
            y: layout.oy + (modelData.y - layout.minY) * layout.k + gap
            width: modelData.w * layout.k - gap * 2
            height: modelData.h * layout.k - gap * 2

            Rectangle {
              id: frame
              anchors.fill: parent
              radius: 12
              color: ms._c("surface", 1, "#131315")
              border.width: tile.sel ? 2 : 1
              border.color: tile.sel ? ms._c("primary", 1, "#9499b2") : ms._c("outline", tileHover.hovered ? 0.6 : 0.3, "#555")
              Behavior on border.color { ColorAnimation { duration: 120 } }
              clip: true

              // current wallpaper, crossfaded to the new one when selected
              Image {
                anchors.fill: parent; anchors.margins: 3
                source: tile.modelData.currentThumb
                fillMode: Image.PreserveAspectCrop; asynchronous: true
                opacity: tile.sel ? 0 : 0.55
                Behavior on opacity { NumberAnimation { duration: 180 } }
              }
              Image {
                anchors.fill: parent; anchors.margins: 3
                source: ms._newThumb
                fillMode: Image.PreserveAspectCrop; asynchronous: true
                opacity: tile.sel ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 180 } }
              }
            }

            // number badge + name
            Rectangle {
              anchors.left: parent.left; anchors.top: parent.top; anchors.margins: 10
              width: 24; height: 24; radius: 12
              color: tile.sel ? ms._c("primary", 1, "#9499b2") : ms._c("surface", 0.8, "#cc131315")
              Text {
                anchors.centerIn: parent
                text: tile.index + 1
                font.family: ms.colors ? ms.colors.font : "sans-serif"
                font.pixelSize: 12; font.weight: Font.DemiBold
                color: tile.sel ? ms._c("primaryText", 1, "#111") : ms._c("surfaceText", 1, "#ddd")
              }
            }
            Rectangle {
              anchors.horizontalCenter: parent.horizontalCenter
              anchors.bottom: parent.bottom; anchors.bottomMargin: 10
              width: nameText.implicitWidth + 18; height: 24; radius: 12
              color: ms._c("surface", 0.8, "#cc131315")
              Text {
                id: nameText
                anchors.centerIn: parent
                text: tile.modelData.name + "  " + tile.modelData.w + "×" + tile.modelData.h
                font.family: ms.colors ? ms.colors.font : "sans-serif"
                font.pixelSize: 11
                color: ms._c("surfaceText", 0.9, "#ddd")
              }
            }

            HoverHandler { id: tileHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: ms._set(tile.index, "selected", !tile.sel) }
          }
        }
      }

      // per-monitor sound (video / Wallpaper Engine only)
      Column {
        visible: ms._hasAudio
        width: parent.width
        spacing: 8
        SectionLabel { colors: ms.colors; text: "Sound" }
        Repeater {
          model: ms._outs
          Row {
            id: aRow
            required property var modelData
            required property int index
            visible: modelData.selected
            spacing: 12
            width: body.width
            Chip {
              colors: ms.colors
              icon: aRow.modelData.audio ? "\u{f057e}" : "\u{f0581}"
              text: aRow.modelData.name
              checked: aRow.modelData.audio
              onClicked: ms._set(aRow.index, "audio", !aRow.modelData.audio)
            }
            Item {
              id: track
              anchors.verticalCenter: parent.verticalCenter
              width: body.width - 220
              height: 22
              opacity: aRow.modelData.audio ? 1 : 0.35
              readonly property real ratio: Math.max(0, Math.min(1, (aRow.modelData.volume ?? 80) / 100))
              Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: 6; radius: 3
                color: ms._c("surfaceText", 0.12, "#333")
                Rectangle { width: parent.width * track.ratio; height: parent.height; radius: 3; color: ms._c("primary", 1, "#9499b2") }
              }
              Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: track.width * track.ratio - width / 2
                width: 16; height: 16; radius: 8
                color: ms._c("primary", 1, "#9499b2")
                border.width: 3; border.color: ms._c("surfaceContainer", 1, "#201f21")
              }
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                preventStealing: true
                function setX(x) { ms._set(aRow.index, "volume", Math.round(Math.max(0, Math.min(1, x / track.width)) * 100)) }
                onPressed: function(m) { setX(m.x) }
                onPositionChanged: function(m) { if (pressed) setX(m.x) }
                onWheel: function(w) {
                  ms._set(aRow.index, "volume", Math.max(0, Math.min(100, (aRow.modelData.volume ?? 80) + (w.angleDelta.y > 0 ? 2 : -2))))
                }
              }
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: (aRow.modelData.volume ?? 80) + "%"
              font.family: ms.colors ? ms.colors.font : "sans-serif"
              font.pixelSize: 12
              font.features: { "tnum": 1 }
              color: ms._c("surfaceText", 0.7, "#aaa")
            }
          }
        }
      }

      // colour scheme
      Column {
        width: parent.width
        spacing: 10
        Item {
          width: parent.width
          height: modeRow.height
          SectionLabel { anchors.verticalCenter: parent.verticalCenter; colors: ms.colors; text: "Colours" }
          Row {
            id: modeRow
            anchors.right: parent.right
            spacing: 6
            Repeater {
              model: ["dark", "light"]
              Chip {
                required property string modelData
                colors: ms.colors
                text: modelData.charAt(0).toUpperCase() + modelData.slice(1)
                icon: modelData === "dark" ? "\u{f0594}" : "\u{f0599}"
                checked: ms._themeMode === modelData
                onClicked: { ms._themeMode = modelData; ms._palettes = ({}); ms._refreshThemes() }
              }
            }
          }
        }
        Flow {
          width: parent.width
          spacing: 8
          Repeater {
            model: ms._schemes
            Rectangle {
              id: sch
              required property string modelData
              readonly property var entry: ms._palettes[ms._schemeKey(modelData)] || null
              readonly property bool ready: !!entry && !!entry.primary && entry.primary.length > 0
              readonly property bool current: modelData === Config.matugenScheme && ms._themeMode === Config.matugenMode
              width: schRow.implicitWidth + 22
              height: 32
              radius: 10
              opacity: (entry && entry._missing) ? 0.3 : 1
              color: current ? ms._c("primary", 0.2, "#339499b2")
                   : schHover.hovered ? ms._c("surfaceText", 0.08, "#15ffffff")
                   : ms._c("surfaceText", 0.04, "#0affffff")
              border.width: 1
              border.color: current ? ms._c("primary", 0.6, "#9499b2") : ms._c("outline", 0.22, "#333")
              Row {
                id: schRow
                anchors.centerIn: parent
                spacing: 8
                Row {
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: -5
                  Repeater {
                    model: sch.ready ? [sch.entry.primary, sch.entry.secondary, sch.entry.tertiary] : ["", "", ""]
                    Rectangle {
                      required property string modelData
                      width: 14; height: 14; radius: 7
                      color: modelData ? modelData : ms._c("surfaceText", 0.12, "#333")
                      border.width: 1.5; border.color: ms._c("surfaceContainer", 1, "#201f21")
                    }
                  }
                }
                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: sch.modelData.replace("scheme-", "").replace("-", " ")
                  font.family: ms.colors ? ms.colors.font : "sans-serif"
                  font.pixelSize: 12
                  color: ms._c("surfaceText", 0.9, "#ddd")
                }
              }
              HoverHandler { id: schHover; cursorShape: sch.ready ? Qt.PointingHandCursor : Qt.ArrowCursor }
              TapHandler { enabled: sch.ready; onTapped: ms.themeApplied(sch.modelData, ms._themeMode, Config.matugenColorIndex) }
            }
          }
        }
      }

      // actions
      Item {
        width: parent.width
        height: 40
        Text {
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          text: "A  select all   ·   Enter  apply   ·   Esc  cancel"
          font.family: ms.colors ? ms.colors.font : "sans-serif"
          font.pixelSize: 11
          color: ms._c("surfaceText", 0.4, "#777")
        }
        Row {
          anchors.right: parent.right
          spacing: 10
          Rectangle {
            width: 96; height: 40; radius: 12
            color: cancelHover.hovered ? ms._c("surfaceText", 0.1, "#22ffffff") : ms._c("surfaceText", 0.05, "#11ffffff")
            Text {
              anchors.centerIn: parent; text: "Cancel"
              font.family: ms.colors ? ms.colors.font : "sans-serif"; font.pixelSize: 14
              color: ms._c("surfaceText", 0.9, "#ddd")
            }
            HoverHandler { id: cancelHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: ms._cancel() }
          }
          Rectangle {
            width: 112; height: 40; radius: 12
            opacity: ms._canApply ? 1 : 0.4
            color: ms._c("primary", applyHover.hovered && ms._canApply ? 0.88 : 1, "#9499b2")
            Text {
              anchors.centerIn: parent; text: "Apply"
              font.family: ms.colors ? ms.colors.font : "sans-serif"; font.pixelSize: 14; font.weight: Font.DemiBold
              color: ms._c("primaryText", 1, "#111")
            }
            HoverHandler { id: applyHover; cursorShape: ms._canApply ? Qt.PointingHandCursor : Qt.ArrowCursor }
            TapHandler { onTapped: ms._accept() }
          }
        }
      }
    }
  }
}
