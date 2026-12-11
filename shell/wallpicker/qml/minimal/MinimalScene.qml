pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import ".."
import "../services"
import "../wallpaper"
import "MinimalLogic.js" as L

// The whole minimal picker for one screen: backdrop, icon rail, slide-out panels,
// the wallpaper view (grid / coverflow / filmstrip / slices / hex), sheets for the big
// tools and the card flip (right click).
// MinimalSelector owns the window and services; this item owns the interaction.
FocusScope {
  id: scene

  property var colors
  property var service
  property var whService
  property var swService
  property var cfg: Config.minimalUi
  property bool coverMode: false          // no compositor help: paint the wallpaper over the windows
  property bool externalBackdrop: false   // the selector draws the preview on its own layer (under bars)
  property bool previewMode: false        // offscreen preview: never apply anything
  signal closeRequested()

  // what's open: "" | "filter" | "audio" | "settings"
  property string panel: ""
  // "" | "wallhaven" | "steam" | "effects" | "advanced"
  property string sheet: ""
  property var previewItem: null
  readonly property var backdropItem: (cfg.previewOnSelect && previewItem) ? previewItem
    : (currentPath ? { type: currentType, path: currentPath, thumb: "" } : null)
  property string toastText: ""
  // a sheet (download menus, effects, settings) or the monitor picker owns all input
  readonly property bool modal: sheet !== "" || picker.visible || flip.open
  // the card CardFlip has lifted out of the view (the view hides it)
  readonly property int liftedIndex: flip.liftIndex
  // the flip's scrim, and a way to turn it back, for windows outside this one (bar strip)
  readonly property real flipScrim: flip.scrim
  function closeFlip() { flip.hide() }
  // overlay mode: only paint a backdrop while previewing something other than the current wallpaper
  readonly property bool previewDiffers: !!(cfg.previewOnSelect && previewItem
    && (previewItem.path !== currentPath || (previewItem.weId || "") !== (currentWeId || "")))

  readonly property bool railRight: cfg.rail.side === "right"
  readonly property var model: service ? service.filteredModel : null

  // ── current wallpaper (for the ring + backdrop fallback) ──
  property string currentPath: ""
  property string currentType: ""
  FileView {
    path: Config.cacheDir + "/last-wallpaper.json"
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      try {
        var j = JSON.parse(text())
        scene.currentPath = j.path || ""
        scene.currentType = j.type || ""
      } catch (e) {}
    }
  }
  readonly property string currentWeId: currentType === "we" ? currentPath.replace(/\/+$/, "").split("/").pop() : ""

  function plain(it) {
    if (!it) return null
    return { name: it.name, type: it.type, thumb: it.thumb, path: it.path, weId: it.weId, videoFile: it.videoFile }
  }

  function toast(msg) { toastText = msg; toastTimer.restart() }

  // ── apply ──
  function applyItem(it, pickMonitors, source) {
    if (!it) return
    // every apply asks for the picker's log: what, from where, with which sheet open
    console.log("[APPLY] " + (source || "?") + " -> " + (it.name || it.weId) + " (" + it.type + ") sheet='" + sheet
      + "' panel='" + panel + "' modal=" + modal + " view.current=" + (view ? view.currentIndex : -1))
    if (previewMode) { toast("Preview mode: would apply " + it.name); return }
    // Enter / Space on the wallpaper that is already on screen would only replay its
    // transition: just close
    if (source === "key" && !pickMonitors && isCurrentItem(it)) { closeRequested(); return }
    if (pickMonitors || Config.wallpaperPerMonitor) { picker.open(it); return }
    doApply(it, null, null, null)
  }
  function isCurrentItem(it) {
    return !!it && ((!!it.weId && it.weId === currentWeId) || (!!it.path && it.path === currentPath))
  }
  function openMonitorSheet(it) { if (it) picker.open(it) }   // used by the preview harness
  // a double click / key repeat would start a second transition over the first one
  property double _lastApplyMs: 0
  function doApply(it, outputs, audioMap, volumeMap) {
    var now = Date.now()
    if (now - _lastApplyMs < 1500) { console.log("[APPLY] ignored: another apply started " + (now - _lastApplyMs) + " ms ago"); return }
    _lastApplyMs = now
    if (it.type === "we") service.applyWE(it.weId, outputs, audioMap, volumeMap)
    else if (it.type === "video") service.applyVideo(it.path, outputs, audioMap, volumeMap)
    else service.applyStatic(it.path, outputs)
  }

  // ── rail actions ──
  function trigger(id) {
    if (id === "filter" || id === "audio" || id === "settings") {
      sheet = ""
      panel = (panel === id) ? "" : id
      return
    }
    if (id === "wallhaven" || id === "steam" || id === "effects") {
      panel = ""
      sheet = (sheet === id) ? "" : id
      return
    }
    if (id === "random") return toggleRandom()
    if (id === "lightDark") return toggleLightDark()
  }

  function toggleRandom() {
    if (previewMode) { toast("Preview mode: random disabled"); return }
    if (DaemonClient.randomRunning) { DaemonClient.randomStop(); toast("Random rotation stopped"); return }
    var types = []
    if (Config.randomIncludeStatic) types.push("static")
    if (Config.randomIncludeVideo) types.push("video")
    if (Config.randomIncludeWE) types.push("we")
    if (types.length === 0) { toast("Pick at least one random source in settings"); return }
    DaemonClient.randomStart(Config.randomInterval, { types: types, favouritesOnly: Config.randomIncludeFavourites })
    toast("Random wallpaper every " + Config.randomInterval + "s")
  }

  function toggleLightDark() {
    var mode = Config.matugenMode === "light" ? "dark" : "light"
    if (previewMode) { toast("Preview mode: would switch to " + mode); return }
    Config.saveKey("matugen.mode", mode)
    DaemonClient.retheme(Config.matugenScheme, mode, Config.matugenColorIndex)
    toast(mode === "light" ? "Light theme" : "Dark theme")
  }

  // ── turn a card over (right click, or i for the selected one) ──
  function cardData(idx) {
    if (!model || idx < 0 || idx >= model.count) return null
    var it = model.get(idx)
    var d = plain(it)
    d.mtime = it.mtime || 0
    d.applyCount = it.applyCount || 0
    return d
  }
  function flipCard(idx, r) {
    var d = cardData(idx)
    if (!d || !view) return
    var p = view.mapToItem(scene, r.x, r.y, r.width, r.height)
    flip.show(d, idx, p, view.cardShape, view.cardRadius, view.cardSlant)
  }
  // keyboard: lifts the selected card out of its slot (scrolled into view first when it
  // has no delegate yet)
  function flipCurrent() {
    if (!view || view.currentIndex < 0) return
    let r = view.cardRect(view.currentIndex)
    if (!r) {
      view.positionAt(view.currentIndex)
      r = view.cardRect(view.currentIndex)
    }
    if (!r) {
      const w = Math.min(320, viewLoader.width / 3)
      const h = view.cardShape === "hex" ? w * 1.06 : w * 9 / 16
      r = Qt.rect((viewLoader.width - w) / 2, (viewLoader.height - h) / 2, w, h)
    }
    flipCard(view.currentIndex, r)
  }
  function cardAction(what, it) {
    if (what === "focus") { scene.forceActiveFocus(); return }
    if (what === "toast") { toast(it.text); return }
    if (!it) return
    if (what === "favourite") { service.toggleFavourite(it.name, it.weId); return }
    flip.hide()
    scene.forceActiveFocus()
    if (what === "apply") applyItem(it, false, "card-flip")
    else if (what === "monitors") applyItem(it, true, "card-flip-monitors")
    else if (what === "effects") { previewItem = it; panel = ""; sheet = "effects" }
    else if (what === "steam") service.openSteamPage(it.weId)
    else if (what === "folder") openFolder(it)
    else if (what === "delete") deleteItem(it)
  }

  function closeTop() {
    if (picker.visible) { picker._cancel(); return true }
    if (flip.open) { flip.hide(); scene.forceActiveFocus(); return true }
    if (sheet !== "") { sheet = ""; scene.forceActiveFocus(); return true }
    if (panel !== "") { panel = ""; scene.forceActiveFocus(); return true }
    return false
  }

  // initial / refreshed selection: the applied wallpaper if visible, else the first
  function selectInitial() {
    if (!model || model.count === 0) return
    var idx = 0
    for (var i = 0; i < model.count; i++) {
      var it = model.get(i)
      if ((currentWeId && it.weId === currentWeId) || (it.path && it.path === currentPath)) { idx = i; break }
    }
    _keepIndex = idx
    if (view) { view.currentIndex = idx; view.positionAt(idx) }
  }
  property bool _initialDone: false
  Component.onCompleted: if (model && model.count > 0) { _initialDone = true; selectInitial() }
  Connections {
    target: scene.service
    function onModelUpdated() {
      if (!scene._initialDone) { scene._initialDone = true; scene.selectInitial(); return }
      // keep the same wallpaper selected when files are added or removed (e.g. a Wallhaven
      // save), instead of keeping the index and letting the preview jump to a neighbour
      var keep = scene.previewItem
      if (keep && scene.model) {
        for (var i = 0; i < scene.model.count; i++) {
          var it = scene.model.get(i)
          if ((keep.weId && it.weId === keep.weId) || (!keep.weId && it.path && it.path === keep.path)) {
            if (scene.view && scene.view.currentIndex !== i) scene.view.currentIndex = i
            return
          }
        }
      }
      if (scene.view && (scene.view.currentIndex >= scene.model.count || scene.view.currentIndex < 0))
        scene.view.currentIndex = scene.model.count > 0 ? 0 : -1
    }
    function onWallpaperApplyFailed(message) { scene.toast("Couldn't apply: " + message) }
    // a download (or new file) while a sheet covers the list: select it once the sheet closes
    function onItemAdded(item) {
      if (scene.sheet !== "" && item && item.path) scene._newPath = item.path
      scene._keepSelectionAfterInsert(item)
    }
  }
  // A download adds its card to the list while the picker is open. The view only keeps an
  // index, so a card inserted before the selection would silently make the selection its
  // neighbour: the card the user is looking at stays selected.
  function _keepSelectionAfterInsert(item) {
    if (!_initialDone || !item || !view || !model || view.currentIndex < 0) return
    var at = -1
    for (var i = 0; i < model.count; i++) {
      var it = model.get(i)
      if (it.name === item.name && (it.weId || "") === (item.weId || "")) { at = i; break }
    }
    if (at >= 0 && at <= view.currentIndex && view.currentIndex + 1 < model.count) {
      view.currentIndex = view.currentIndex + 1
      _keepIndex = view.currentIndex
    }
  }
  property string _newPath: ""
  onSheetChanged: {
    if (sheet !== "" || !_newPath || !model) return
    var p = _newPath
    _newPath = ""
    for (var i = 0; i < model.count; i++) {
      if (model.get(i).path === p) {
        _keepIndex = i
        if (view) { view.currentIndex = i; view.positionAt(i) }
        return
      }
    }
  }

  // debounce backdrop decoding while the selection moves
  Timer {
    id: previewTimer
    interval: 140
    onTriggered: scene.previewItem = scene.plain(scene.view ? scene.view.currentItem : null)
  }
  Timer { id: toastTimer; interval: 2600; onTriggered: scene.toastText = "" }

  // ── keyboard ──
  focus: true
  Keys.onPressed: function(e) {
    if (filterBody.searchFocused || filterBar.searchFocused) return
    var ctrl = (e.modifiers & Qt.ControlModifier)
    var k = ""
    switch (e.key) {
    case Qt.Key_Left: k = "left"; break
    case Qt.Key_Right: k = "right"; break
    case Qt.Key_Up: k = "up"; break
    case Qt.Key_Down: k = "down"; break
    case Qt.Key_Home: k = "home"; break
    case Qt.Key_End: k = "end"; break
    case Qt.Key_PageUp: k = "pageup"; break
    case Qt.Key_PageDown: k = "pagedown"; break
    case Qt.Key_H: if (!ctrl) k = "left"; break
    case Qt.Key_L: if (!ctrl) k = "right"; break
    case Qt.Key_K: if (!ctrl) k = "up"; break
    case Qt.Key_J: if (!ctrl) k = "down"; break
    }
    if (sheet !== "" || picker.visible || flip.open) {
      if (e.key === Qt.Key_Escape || (flip.open && !picker.visible && e.key === Qt.Key_I)) { closeTop(); e.accepted = true }
      return
    }
    if ((e.key === Qt.Key_I && !ctrl) || e.key === Qt.Key_Menu) {
      flipCurrent()
      e.accepted = true
      return
    }
    if (k !== "") {
      if (view) view.navigate(k)
      e.accepted = true
      return
    }
    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) {
      if (view) applyItem(plain(view.currentItem), !!ctrl, "key")
      e.accepted = true
    } else if (e.key === Qt.Key_Escape) {
      if (!closeTop()) closeRequested()
      e.accepted = true
    } else if (e.key === Qt.Key_Slash || (ctrl && e.key === Qt.Key_F)) {
      filterBar.focusSearch()
      e.accepted = true
    } else if (ctrl && e.key === Qt.Key_X) {
      service.selectedTypeFilter = ""; service.selectedColorFilter = -1
      service.favouriteFilterActive = false; service.nameQuery = ""
      e.accepted = true
    }
  }

  // ── layers ──
  Backdrop {
    id: backdrop
    anchors.fill: parent
    colors: scene.colors
    item: scene.backdropItem
    solid: scene.coverMode
    tint: scene.coverMode ? 0.28 : 0
    visible: !scene.externalBackdrop
    opacity: (scene.coverMode || scene.previewDiffers) ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
  }

  // clicking empty space closes whatever is open, then the picker
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onClicked: { scene.forceActiveFocus(); if (!scene.closeTop()) scene.closeRequested() }
  }

  IconRail {
    id: rail
    z: 5
    enabled: !scene.modal
    colors: scene.colors
    railCfg: scene.cfg.rail
    // auto-hide: parked just past the screen edge until revealed
    x: scene.railShown ? (scene.railRight ? scene.width - width - 24 : 24)
      : (scene.railRight ? scene.width + 8 : -width - 8)
    Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    opacity: scene.railShown ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 180 } }
    anchors.verticalCenter: parent.verticalCenter
    activeId: scene.panel !== "" ? scene.panel : scene.sheet
    onIds: DaemonClient.randomRunning ? ["random"] : []
    iconOverrides: ({
      lightDark: Config.matugenMode === "light" ? "\u{f0599}" : "\u{f0594}",
      audio: Config.wallpaperMute ? "\u{f075f}" : "\u{f057e}"
    })
    onTriggered: function(id, kind) { scene.trigger(id) }
    HoverHandler { id: railHover }
  }

  // ── auto-hiding rail (minimalUi.rail.autoHide) ──
  // Shown while the cursor is on the screen edge or the rail, or a panel/sheet is open
  // (also when opened from the keyboard, e.g. / for search); hides 400 ms after leaving.
  readonly property bool railAutoHide: !!cfg.rail.autoHide
  property bool _railPeek: false
  readonly property bool _railHeld: edgeHover.hovered || railHover.hovered || panel !== "" || sheet !== ""
  readonly property bool railShown: !railAutoHide || _railPeek || _railHeld
  on_RailHeldChanged: {
    if (_railHeld) { railHideTimer.stop(); _railPeek = true }
    else railHideTimer.restart()
  }
  Timer { id: railHideTimer; interval: 400; onTriggered: scene._railPeek = false }
  Item {
    id: edgeStrip
    z: 6
    visible: scene.railAutoHide
    width: 6
    height: parent.height
    x: scene.railRight ? parent.width - width : 0
    HoverHandler { id: edgeHover }
  }

  // side panels share one slot; x mirrors for a right-hand rail
  component Slot: SidePanel {
    z: 4
    colors: scene.colors
    anchorX: scene.railRight ? rail.x : rail.x + rail.width
    x: scene.railRight
      ? (open ? anchorX - 12 - width : anchorX - width * 0.65)
      : (open ? anchorX + 12 : anchorX - width * 0.35)
    anchors.verticalCenter: parent.verticalCenter
    height: Math.min(scene.height - 120, 760)
    onCloseRequested: { scene.panel = ""; scene.forceActiveFocus() }
  }

  Slot {
    enabled: !scene.modal
    title: "Library"
    open: scene.panel === "filter"
    height: Math.min(scene.height - 120, filterBody.contentHeight + 52 + 20)
    FilterPanel {
      id: filterBody
      anchors.fill: parent
      colors: scene.colors
      service: scene.service
      onEscapePressed: scene.forceActiveFocus()
    }
  }
  Slot {
    enabled: !scene.modal
    title: "Audio"
    open: scene.panel === "audio"
    height: 260
    AudioPanel { anchors.fill: parent; colors: scene.colors }
  }
  Slot {
    enabled: !scene.modal
    title: "Settings"
    open: scene.panel === "settings"
    height: Math.min(scene.height - 120, settingsBody.contentHeight + 52 + 20)
    SettingsBody {
      id: settingsBody
      anchors.fill: parent
      colors: scene.colors
      cfg: scene.cfg
      onAdvancedRequested: { scene.panel = ""; scene.sheet = "advanced" }
    }
  }

  // ── wallpaper view ──
  readonly property real _panelShift: panel !== "" ? 332 : 0
  // an auto-hidden rail only makes room while a panel is open beside it
  readonly property real _sideInset: (railAutoHide && panel === "") ? 64 : 24 + rail.width + 32
  property real _leftInset: (railRight ? 64 : _sideInset + _panelShift)
  property real _rightInset: (railRight ? _sideInset + _panelShift : 64)
  Behavior on _leftInset { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
  Behavior on _rightInset { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
  // room the view may use (see WallView)
  readonly property real viewAvailWidth: Math.max(200, width - _leftInset - _rightInset - 28)
  readonly property real viewAvailHeight: Math.max(200, height - 250)
  readonly property var view: viewLoader.item
  readonly property bool _framed: !!view && view.framed
  property int _keepIndex: -1

  // frosted card the view floats on, so it reads over any wallpaper
  Rectangle {
    id: gridCard
    z: 1
    visible: scene._framed
    x: Math.min(viewLoader.x, filterBar.x) - 14
    y: viewLoader.y - 14
    width: Math.max(viewLoader.width, filterBar.width) + 28
    height: viewLoader.height + 14 + 14 + filterBar.height + 40
    radius: 18
    color: scene.colors ? scene.colors.alpha(scene.colors.surface, 0.78) : "#c8131315"
    border.width: 1
    border.color: scene.colors ? scene.colors.alpha(scene.colors.outline, 0.18) : "#33ffffff"
    opacity: viewLoader.opacity
  }

  // Clicks on the card, between thumbnails, around the search bar or just past
  // the card's edge are "inside": they only take keyboard focus back, never
  // close the picker. Padded so a near miss still counts.
  MouseArea {
    z: 1
    readonly property real pad: 40
    x: Math.min(viewLoader.x, filterBar.x) - pad
    y: viewLoader.y - pad
    width: Math.max(viewLoader.width, filterBar.width) + pad * 2
    height: viewLoader.height + 14 + filterBar.height + 40 + pad * 2
    enabled: !scene.modal
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onClicked: scene.forceActiveFocus()
    onWheel: function(w) { w.accepted = false }
  }

  Loader {
    id: viewLoader
    z: 2
    enabled: !scene.modal      // no hover-select / clicks behind a sheet or the monitor picker
    source: L.viewFile(scene.cfg.view)
    width: scene.view ? Math.min(scene.viewAvailWidth, scene.view.implicitWidth) : 0
    height: scene.view ? Math.min(scene.viewAvailHeight, scene.view.implicitHeight) : 0
    x: scene._leftInset + 14 + (scene.viewAvailWidth - width) / 2
    y: Math.round((scene.height - height - 26 - 44) / 2)
    opacity: scene.sheet !== "" ? 0.2 : 1
    Behavior on opacity { NumberAnimation { duration: 200 } }
    onLoaded: {
      const v = scene.view
      v.host = scene
      // switching views keeps the selection
      if (scene._keepIndex >= 0 && scene.model && scene._keepIndex < scene.model.count) {
        v.currentIndex = scene._keepIndex
        v.positionAt(scene._keepIndex)
      }
    }
  }
  Connections {
    target: scene.view
    function onCurrentIndexChanged() {
      if (scene.view.currentIndex >= 0) scene._keepIndex = scene.view.currentIndex
      previewTimer.restart()
    }
    function onActivated(it, pick) { scene.applyItem(scene.plain(it), pick, "click") }
    function onContextRequested(it, px, py) {
      scene.flipCard(scene.view.contextIndex, scene.view.contextRect)
    }
  }

  // search + filters, between the view and the key hints
  ViewFilterBar {
    id: filterBar
    z: 3
    enabled: !scene.modal
    colors: scene.colors
    service: scene.service
    backed: !scene._framed
    width: implicitWidth
    height: implicitHeight
    x: Math.round(viewLoader.x + (viewLoader.width - width) / 2)
    y: viewLoader.y + viewLoader.height + 14
    opacity: viewLoader.opacity
    onSearchDone: scene.forceActiveFocus()
  }

  // count + key hints, under the card (or the unframed view)
  Text {
    z: 3
    y: scene._framed ? gridCard.y + gridCard.height - 28 : filterBar.y + filterBar.height + 12
    x: viewLoader.x + (viewLoader.width - width) / 2
    opacity: viewLoader.opacity
    text: (scene.model ? scene.model.count : 0) + " wallpapers   ·   "
      + (WallpaperAnalysisService.running && WallpaperAnalysisService.total > 0
         ? "tagging " + WallpaperAnalysisService.progress + "/" + WallpaperAnalysisService.total + "   ·   " : "")
      + (scene.view && scene.view.navHint ? scene.view.navHint + "   ·   " : "")
      + "↵ apply   ·   ctrl ↵ pick monitors   ·   / search   ·   esc close"
    font.family: scene.colors ? scene.colors.font : "monospace"
    font.pixelSize: 11
    color: scene.colors ? scene.colors.alpha(scene.colors.surfaceText, scene._framed ? 0.45 : 0.7) : "#888"
    style: scene._framed ? Text.Normal : Text.Raised      // straight on the wallpaper: keep it readable
    styleColor: "#90000000"
  }

  // ── sheets ──
  Sheet {
    id: sheetLayer
    anchors.fill: parent
    z: 20
    colors: scene.colors
    open: scene.sheet !== ""
    contentWidth: (scene.sheet === "wallhaven" || scene.sheet === "steam") ? Math.min(1400, scene.width - 160)
      : scene.sheet === "effects" ? Math.min(1240, scene.width - 160)
      : scene.sheet === "advanced" ? Math.min(1100, scene.width - 160) : -1
    content: scene.sheet === "wallhaven" ? whC
      : scene.sheet === "steam" ? swC
      : scene.sheet === "effects" ? fxC
      : scene.sheet === "advanced" ? advC : null
    onCloseRequested: { scene.sheet = ""; scene.forceActiveFocus() }
  }
  Component {
    id: whC
    MinimalWallhaven {
      colors: scene.colors
      whService: scene.whService
      browserVisible: true
      onEscapePressed: { scene.sheet = ""; scene.forceActiveFocus() }
    }
  }
  Component {
    id: swC
    MinimalSteam {
      colors: scene.colors
      swService: scene.swService
      browserVisible: true
      onEscapePressed: { scene.sheet = ""; scene.forceActiveFocus() }
    }
  }
  Component {
    id: fxC
    MinimalEffects {
      colors: scene.colors
      selectedPath: (scene.previewItem && scene.previewItem.type === "static") ? scene.previewItem.path
        : (scene.currentType === "static" ? scene.currentPath : "")
      onCloseRequested: { scene.sheet = ""; scene.forceActiveFocus() }
    }
  }
  Component {
    id: advC
    MinimalSettings {
      colors: scene.colors
      service: scene.service
      previewMode: scene.previewMode
      onCloseRequested: { scene.sheet = ""; scene.forceActiveFocus() }
      onThemeChanged: function(scheme, mode, colorIndex) {
        if (scene.previewMode) return
        DaemonClient.retheme(scheme, mode, (typeof colorIndex === "number") ? colorIndex : Config.matugenColorIndex)
      }
    }
  }

  CardFlip {
    id: flip
    anchors.fill: parent
    z: 30
    colors: scene.colors
    service: scene.service
    onAction: function(what, it) { scene.cardAction(what, it) }
    onTagSearch: function(tag) {
      flip.hide()
      scene.service.nameQuery = tag
      scene.forceActiveFocus()
      scene.toast("Showing wallpapers tagged " + tag)
    }
  }

  // ── delete / open folder ──
  // Where the wallpaper lives on disk: the file for static/video items, the Workshop
  // item's folder for scenes and Workshop videos. "" if it can't be worked out.
  function itemTarget(it) {
    if (!it) return ""
    if (it.type === "we") {
      var id = it.weId ? String(it.weId) : ""
      return (Config.weDir && /^[0-9]+$/.test(id)) ? Config.weDir.replace(/\/+$/, "") + "/" + id : ""
    }
    return it.path || ""
  }

  function openFolder(it) {
    if (previewMode) { toast("Preview mode: would open the folder of " + it.name); return }
    var target = itemTarget(it)
    if (!target) { toast("Can't find the folder for " + it.name); return }
    // a Workshop item is itself a folder; a plain wallpaper opens its parent folder
    var dir = it.type === "we" ? target : target.replace(/\/[^\/]*$/, "")
    openProc.command = ["xdg-open", dir || "/"]
    openProc.running = true
  }
  Process { id: openProc }

  // Permanently deletes the file (or the Workshop item's folder), then asks the daemon to
  // forget it. By then the file is already gone, so the daemon's wall.delete only clears
  // the database row and broadcasts skwd.wall.file_removed.
  function deleteItem(it) {
    if (!it || trashProc.running) return
    if (previewMode) { toast("Preview mode: would delete " + it.name); return }
    var target = itemTarget(it)
    // never rm -r anything that isn't clearly one wallpaper
    if (!target || target === "/" || target.indexOf("/") !== 0) { toast("Can't find the file for " + it.name); return }
    trashProc.item = { name: it.name, type: it.type, weId: it.weId || "" }
    trashProc.command = it.type === "we" ? ["rm", "-rf", "--", target] : ["rm", "-f", "--", target]
    trashProc.running = true
  }

  Process {
    id: trashProc
    property var item: null
    stderr: StdioCollector { id: trashErr }
    onExited: function(code) {
      var it = trashProc.item
      trashProc.item = null
      if (!it) return
      if (code !== 0) {
        scene.toast("Couldn't delete: " + (trashErr.text.trim() || ("exit " + code)))
        return
      }
      scene.service.deleteWallpaperItem(it.type, it.name, it.weId)
      scene.toast(it.type === "we"
        ? "Deleted. Unsubscribe on Steam too, or it will download again"
        : "Deleted " + it.name)
    }
  }

  MonitorSheet {
    id: picker
    anchors.fill: parent
    z: 40
    colors: scene.colors
    wallpaperService: scene.service
    onAccepted: function(it, outputs, audioMap, volumeMap) { scene.doApply(it, outputs, audioMap, volumeMap) }
    onThemeApplied: function(scheme, mode, colorIndex) {
      if (scene.previewMode) return
      Config.saveKey("matugen.schemeType", scheme)
      Config.saveKey("matugen.mode", mode)
      Config.saveKey("matugen.colorIndex", colorIndex)
      DaemonClient.retheme(scheme, mode, colorIndex)
    }
  }

  // toast
  Rectangle {
    z: 50
    anchors.horizontalCenter: viewLoader.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 44
    width: toastLabel.implicitWidth + 32
    height: 36
    radius: 18
    opacity: scene.toastText !== "" ? 1 : 0
    visible: opacity > 0.01
    Behavior on opacity { NumberAnimation { duration: 180 } }
    color: scene.colors ? scene.colors.alpha(scene.colors.surfaceContainerHigh, 0.95) : "#2a2a2b"
    border.width: 1
    border.color: scene.colors ? scene.colors.alpha(scene.colors.outline, 0.3) : "#555"
    Text {
      id: toastLabel
      anchors.centerIn: parent
      text: scene.toastText
      font.family: scene.colors ? scene.colors.font : "monospace"
      font.pixelSize: 12
      color: scene.colors ? scene.colors.surfaceText : "#ddd"
    }
  }
}
