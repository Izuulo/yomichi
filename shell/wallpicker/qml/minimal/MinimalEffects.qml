pragma ComponentBehavior: Bound
import QtQuick
import ".."
import "../services"

// Effects sheet in the minimal style: large live preview on the left, effects (grouped by
// category) and their parameters on the right. Same daemon calls as wallpaper/EffectsPanel.qml:
// effects.list, EffectsService.preview / commit / discard, applyStatic for "Save & apply".
Item {
  id: fx

  property var colors
  property string selectedPath: ""
  signal closeRequested()

  property var _effects: []
  property string _effectId: ""
  property var _paramValues: ({})
  property string _appliedPath: ""
  property string _previewPath: ""
  property string _statusText: ""
  property string _lockedPath: ""
  property bool _pendingApply: false
  property bool _didInitialPreview: false

  readonly property string _sourcePath: _lockedPath.length > 0 ? _lockedPath : _appliedPath
  readonly property string _sourceName: _sourcePath ? _sourcePath.substring(_sourcePath.lastIndexOf("/") + 1) : ""
  readonly property string _displayPath: _previewPath.length > 0 ? _previewPath : _sourcePath
  readonly property var _selectedEffect: {
    for (var i = 0; i < _effects.length; i++) if (_effects[i].id === _effectId) return _effects[i]
    return null
  }
  readonly property var _categoryOrder: ["Colour", "Tone", "Stylize", "Distort", "Adjust", "Transform"]
  readonly property var _groups: {
    var by = {}, names = []
    for (var i = 0; i < _effects.length; i++) {
      var c = _effects[i].category || "Other"
      if (!by[c]) { by[c] = []; names.push(c) }
      by[c].push({ value: _effects[i].id, label: _effects[i].label })
    }
    var order = _categoryOrder
    names.sort(function(a, b) {
      var ia = order.indexOf(a), ib = order.indexOf(b)
      return (ia < 0 ? 99 : ia) - (ib < 0 ? 99 : ib)
    })
    return names.map(function(n) { return { name: n, items: by[n] } })
  }

  // parent is the Sheet's Loader (sized by us); the Sheet itself fills the scene
  implicitHeight: Math.min(760, (parent && parent.parent ? parent.parent.height : 900) - 140)
  height: implicitHeight
  focus: true
  Keys.onEscapePressed: _cancel()

  function _hex(c) {
    if (typeof c === "string") return c
    function pair(f) { var s = Math.round(f * 255).toString(16); return s.length === 1 ? "0" + s : s }
    return "#" + pair(c.r) + pair(c.g) + pair(c.b)
  }
  function _resetParams() {
    var v = {}, eff = _selectedEffect
    if (eff && eff.params) for (var i = 0; i < eff.params.length; i++) v[eff.params[i].id] = eff.params[i]["default"]
    _paramValues = v
  }
  function _setParam(id, value) {
    var v = {}
    for (var k in _paramValues) v[k] = _paramValues[k]
    v[id] = value
    _paramValues = v
    _schedulePreview()
  }
  function _outboundParams() {
    var out = {}
    for (var k in _paramValues) {
      var v = _paramValues[k]
      out[k] = (typeof v === "object" && v !== null && "r" in v) ? _hex(v) : v
    }
    return out
  }
  function _schedulePreview() { if (_sourcePath && _selectedEffect) previewDebounce.restart() }
  function _launchPreview() {
    if (!_sourcePath || !_selectedEffect) return
    _discardCurrent()
    _statusText = ""
    EffectsService.preview(_effectId, _sourcePath, _outboundParams())
  }
  function _discardCurrent() {
    if (_previewPath.length > 0) { EffectsService.discard(_previewPath); _previewPath = "" }
  }
  function _cancel() { previewDebounce.stop(); _discardCurrent(); closeRequested() }
  function _save(apply) {
    if (_previewPath.length === 0 || EffectsService.busy) return
    _pendingApply = apply
    EffectsService.commit(_previewPath, _sourcePath, _effectId, _outboundParams())
  }
  function _maybeInitialPreview() {
    if (_didInitialPreview || _effects.length === 0 || !_sourcePath || !_selectedEffect) return
    _didInitialPreview = true
    _schedulePreview()
  }
  function _pick(id) {
    if (id === _effectId) return
    _effectId = id
    _resetParams()
    _schedulePreview()
  }

  Timer { id: previewDebounce; interval: 350; onTriggered: fx._launchPreview() }

  Connections {
    target: DaemonClient
    function onWallpaperApplied(type, name, path, weId, key) { fx._appliedPath = path || "" }
  }
  Connections {
    target: EffectsService
    function onPreviewed(p) { fx._previewPath = p; fx._statusText = "" }
    function onCommitted(p) {
      fx._previewPath = ""
      if (fx._pendingApply) { fx._pendingApply = false; DaemonClient.applyStatic(p, [], []) }
      fx._statusText = "Saved to " + p
    }
    function onFailed(error) { fx._pendingApply = false; fx._statusText = "Failed: " + error }
  }

  Component.onCompleted: {
    _lockedPath = selectedPath
    DaemonClient.call("effects.list", {}, function(result, err) {
      if (!err && result && result.effects) {
        fx._effects = result.effects
        if (fx._effects.length > 0) { fx._effectId = fx._effects[0].id; fx._resetParams() }
      }
      fx._maybeInitialPreview()
    })
    DaemonClient.call("status", {}, function(result, err) {
      if (!err && result && result.current_wallpaper) fx._appliedPath = result.current_wallpaper
      fx._maybeInitialPreview()
    })
  }

  // ── preview ──
  Rectangle {
    id: previewCard
    anchors.left: parent.left
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: parent.width * 0.6
    radius: fx.colors ? fx.colors.radiusThumb : 12
    color: fx.colors ? fx.colors.alpha(fx.colors.shadow, 0.35) : "#111"
    clip: true

    Image {
      id: lower
      anchors.fill: parent
      fillMode: Image.PreserveAspectFit
      asynchronous: true
      sourceSize.width: 1600
    }
    Image {
      id: upper
      anchors.fill: parent
      fillMode: Image.PreserveAspectFit
      asynchronous: true
      sourceSize.width: 1600
      opacity: 0
      source: fx._displayPath ? "file://" + fx._displayPath : ""
      onStatusChanged: {
        if (status !== Image.Ready || !fx._displayPath) return
        if (lower.source.toString() === "") { lower.source = source; opacity = 0 }
        else crossfade.restart()
      }
    }
    NumberAnimation {
      id: crossfade
      target: upper; property: "opacity"; from: 0; to: 1; duration: 260; easing.type: Easing.OutCubic
      onStopped: { lower.source = upper.source; upper.opacity = 0 }
    }

    Text {
      visible: !fx._sourcePath
      anchors.centerIn: parent
      width: parent.width - 80
      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.WordWrap
      text: "Pick a wallpaper first, or apply one as the active wallpaper."
      font.family: fx.colors ? fx.colors.font : "sans"
      font.pixelSize: 13
      color: fx.colors ? fx.colors.alpha(fx.colors.surfaceText, 0.5) : "#888"
    }

    // badges
    Row {
      anchors.left: parent.left
      anchors.top: parent.top
      anchors.margins: 12
      spacing: 6
      Repeater {
        model: [
          { show: fx._previewPath.length > 0 && !EffectsService.busy, t: "Preview" },
          { show: EffectsService.busy, t: "Rendering…" }
        ]
        Rectangle {
          required property var modelData
          visible: modelData.show
          width: bt.implicitWidth + 18; height: 24; radius: 12
          color: fx.colors ? fx.colors.alpha(fx.colors.surface, 0.8) : "#c0101010"
          Text {
            id: bt
            anchors.centerIn: parent
            text: parent.modelData.t
            font.family: fx.colors ? fx.colors.font : "sans"
            font.pixelSize: 11
            font.weight: Font.Medium
            color: fx.colors ? fx.colors.surfaceText : "#ddd"
          }
        }
      }
    }
  }

  // ── controls ──
  Item {
    id: side
    anchors.left: previewCard.right
    anchors.leftMargin: 24
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.bottom: parent.bottom

    // header
    Item {
      id: header
      width: parent.width
      height: 44
      Column {
        anchors.left: parent.left
        anchors.right: closeBtn.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Text {
          text: "Effects"
          font.family: fx.colors ? fx.colors.font : "sans"
          font.pixelSize: 18
          font.weight: Font.DemiBold
          color: fx.colors ? fx.colors.surfaceText : "#eee"
        }
        Text {
          width: parent.width
          elide: Text.ElideMiddle
          text: fx._sourceName ? fx._sourceName : "No wallpaper selected"
          font.family: fx.colors ? fx.colors.font : "sans"
          font.pixelSize: 11
          color: fx.colors ? fx.colors.alpha(fx.colors.surfaceText, 0.5) : "#888"
        }
      }
      MButton {
        id: closeBtn
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 34
        colors: fx.colors
        icon: "\u{f0156}"
        onClicked: fx._cancel()
      }
    }

    Flickable {
      id: flick
      anchors.top: header.bottom
      anchors.topMargin: 12
      anchors.bottom: footer.top
      anchors.bottomMargin: 12
      width: parent.width
      contentHeight: body.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds

      Column {
        id: body
        width: flick.width
        spacing: 14

        Repeater {
          model: fx._groups
          Column {
            required property var modelData
            width: body.width
            spacing: 6
            SectionLabel { colors: fx.colors; text: parent.modelData.name }
            MChoice {
              width: parent.width
              colors: fx.colors
              model: parent.modelData.items
              value: fx._effectId
              onChosen: function(v) { fx._pick(v) }
            }
          }
        }

        Rectangle {
          visible: !!fx._selectedEffect
          width: body.width; height: 1
          color: fx.colors ? fx.colors.alpha(fx.colors.outline, 0.2) : "#333"
        }

        Column {
          visible: !!fx._selectedEffect
          width: body.width
          spacing: 4
          Text {
            text: fx._selectedEffect ? fx._selectedEffect.label : ""
            font.family: fx.colors ? fx.colors.font : "sans"
            font.pixelSize: 14
            font.weight: Font.DemiBold
            color: fx.colors ? fx.colors.surfaceText : "#eee"
          }
          Text {
            visible: text !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            text: fx._selectedEffect && fx._selectedEffect.description ? fx._selectedEffect.description : ""
            font.family: fx.colors ? fx.colors.font : "sans"
            font.pixelSize: 11
            lineHeight: 1.15
            color: fx.colors ? fx.colors.alpha(fx.colors.surfaceText, 0.55) : "#888"
          }
          Text {
            visible: fx._selectedEffect && (!fx._selectedEffect.params || fx._selectedEffect.params.length === 0)
            text: "No settings for this effect."
            font.family: fx.colors ? fx.colors.font : "sans"
            font.pixelSize: 11
            color: fx.colors ? fx.colors.alpha(fx.colors.surfaceText, 0.4) : "#777"
          }
        }

        Repeater {
          model: fx._selectedEffect ? fx._selectedEffect.params : []
          delegate: MRow {
            id: pr
            required property var modelData
            readonly property var cur: fx._paramValues[modelData.id] !== undefined ? fx._paramValues[modelData.id] : modelData["default"]
            readonly property bool isNum: modelData.type === "integer" || modelData.type === "number"
            readonly property real lo: modelData.min !== undefined ? modelData.min : 0
            readonly property real hi: modelData.max !== undefined ? modelData.max : 100
            readonly property bool useSlider: isNum && (hi - lo) <= 500
            colors: fx.colors
            label: modelData.label || modelData.id
            wide: modelData.type === "dropdown" || useSlider

            Loader {
              width: pr.wide ? pr.width : implicitWidth
              sourceComponent: pr.modelData.type === "dropdown" ? ddC
                : pr.modelData.type === "color" ? colC
                : pr.useSlider ? sliderC : numC
              Component {
                id: ddC
                MChoice {
                  colors: fx.colors
                  model: (pr.modelData.options || []).map(function(o) { return { value: o.mode, label: o.label } })
                  value: pr.cur
                  onChosen: function(v) { fx._setParam(pr.modelData.id, v) }
                }
              }
              Component {
                id: colC
                MColor {
                  colors: fx.colors
                  value: fx._hex(pr.cur || "#000000")
                  onCommitted: function(v) { fx._setParam(pr.modelData.id, v) }
                }
              }
              Component {
                id: sliderC
                MSlider {
                  colors: fx.colors
                  from: pr.lo; to: pr.hi
                  decimals: pr.modelData.type === "integer" ? 0 : (pr.modelData.decimals !== undefined ? pr.modelData.decimals : ((pr.hi - pr.lo) <= 5 ? 2 : 1))
                  stepSize: pr.modelData.type === "integer" ? 1 : Math.pow(10, -decimals)
                  value: Number(pr.cur)
                  onCommitted: function(v) { fx._setParam(pr.modelData.id, v) }
                }
              }
              Component {
                id: numC
                MNumber {
                  colors: fx.colors
                  min: pr.lo; max: pr.hi
                  decimals: pr.modelData.type === "integer" ? 0 : 2
                  step: pr.modelData.type === "integer" ? 1 : 0.1
                  value: Number(pr.cur)
                  onCommitted: function(v) { fx._setParam(pr.modelData.id, v) }
                }
              }
            }
          }
        }

        Text {
          width: body.width
          wrapMode: Text.WordWrap
          textFormat: Text.RichText
          text: "Theme recolouring is a Rust port of <a href=\"https://github.com/Achno/gowall\">gowall</a> by Achno."
          font.family: fx.colors ? fx.colors.font : "sans"
          font.pixelSize: 10
          color: fx.colors ? fx.colors.alpha(fx.colors.surfaceText, 0.35) : "#666"
          linkColor: fx.colors ? fx.colors.alpha(fx.colors.primary, 0.8) : "#9499b2"
          onLinkActivated: function(link) { Qt.openUrlExternally(link) }
          HoverHandler { cursorShape: parent.hoveredLink ? Qt.PointingHandCursor : Qt.ArrowCursor }
        }
      }
    }

    // footer
    Column {
      id: footer
      anchors.bottom: parent.bottom
      width: parent.width
      spacing: 10
      Text {
        visible: fx._statusText !== ""
        width: parent.width
        elide: Text.ElideMiddle
        text: fx._statusText
        font.family: fx.colors ? fx.colors.font : "sans"
        font.pixelSize: 11
        color: !fx.colors ? "#999" : fx._statusText.indexOf("Failed") === 0 ? fx.colors.error : fx.colors.alpha(fx.colors.surfaceText, 0.6)
      }
      Row {
        anchors.right: parent.right
        spacing: 8
        MButton { colors: fx.colors; text: "Cancel"; onClicked: fx._cancel() }
        MButton {
          colors: fx.colors; text: "Save"
          enabled: fx._previewPath.length > 0 && !EffectsService.busy
          onClicked: fx._save(false)
        }
        MButton {
          colors: fx.colors; text: "Save & apply"; primary: true
          enabled: fx._previewPath.length > 0 && !EffectsService.busy
          onClicked: fx._save(true)
        }
      }
    }
  }
}
