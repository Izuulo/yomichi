pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import "../services"
import "MinimalLogic.js" as L

// Honeycomb of pointy-top hexagons (minimalUi.view "hex"): rows of equal count, odd rows
// shifted half a cell right and tucked a quarter hex up into the row above.
// A ListView of rows keeps creation lazy; each row repeats `columns` hexes. See WallView.
WallView {
  id: hv

  readonly property int columns: Math.max(4, (cfg ? cfg.grid.columns : 5) + 1)
  readonly property int thumbHeight: cfg ? cfg.grid.thumbHeight : 180
  property real fade: 72            // px of fade at top and bottom
  property real gap: 8              // px between neighbouring hexes
  // tile size: ~0.8 of a grid cell wide, capped so columns + half a cell fit
  readonly property real _cellW: Math.floor(Math.min(Math.round((thumbHeight * 16 / 9 + 14) * 0.8),
                                                     availWidth / (columns + 0.5)))
  readonly property real _cellH: Math.round(_cellW * 1.06)   // a little flatter than regular (1.155)
  readonly property real _rowStep: _cellH * 0.75             // rows overlap by the roof height
  readonly property real _hexW: _cellW - gap
  readonly property real _hexH: _cellH - gap * 1.1
  readonly property int _rows: Math.ceil(count / columns)
  implicitWidth: Math.min(availWidth, columns * _cellW + _cellW / 2)
  // about four rows of hexes
  implicitHeight: Math.min(availHeight, Math.round(3 * _rowStep + _cellH + fade * 1.2))
  navHint: ""
  busy: rows.moving
  cardShape: "hex"

  // bumped on any model change so hexes re-read model.get(idx)
  property int _rev: 0
  Connections {
    target: hv.model
    ignoreUnknownSignals: true
    function onCountChanged() { hv._rev++ }
    function onDataChanged() { hv._rev++ }
  }

  function navigate(key) {
    const n = L.gridNav(currentIndex, key, columns, count)
    if (n >= 0) { currentIndex = n; ensureVisible(n) }
    return true
  }

  function _rowTop(idx) { return rows.originY + Math.floor(idx / columns) * _rowStep }

  // Scroll just enough that the selected hex sits clear of the faded edges.
  // Works from the running animation's target so held keys don't stutter.
  function ensureVisible(idx) {
    if (idx < 0) return
    keyboardNav = true
    const top = _rowTop(idx)
    const bottom = top + _cellH
    const pad = fade * 0.8
    const cur = scrollAnim.running ? scrollAnim.to : rows.contentY
    let target = cur
    if (top - pad < cur) target = top - pad
    else if (bottom + pad > cur + rows.height) target = bottom + pad - rows.height
    target = Math.max(rows._minY, Math.min(rows._maxY, target))
    wheelAnim.stop()
    if (target !== cur) { scrollAnim.to = target; scrollAnim.restart() }
  }

  function positionAt(idx) {
    if (idx < 0) return
    scrollAnim.stop()
    wheelAnim.stop()
    rows.forceLayout()
    const target = _rowTop(idx) + _cellH / 2 - rows.height / 2
    rows.contentY = Math.max(rows._minY, Math.min(rows._maxY, target))
  }

  // one shared hexagon alpha mask (every hex is the same size)
  Item {
    id: hexMask
    width: hv._hexW
    height: hv._hexH
    visible: false
    layer.enabled: hv.fx
    Shape {
      anchors.fill: parent
      preferredRendererType: Shape.CurveRenderer
      HexPath { w: hexMask.width; h: hexMask.height; fillColor: "white"; strokeColor: "transparent" }
    }
  }

  component HexPath: ShapePath {
    id: hp
    property real w
    property real h
    startX: w / 2; startY: 0
    PathLine { x: hp.w;     y: hp.h / 4 }
    PathLine { x: hp.w;     y: hp.h * 3 / 4 }
    PathLine { x: hp.w / 2; y: hp.h }
    PathLine { x: 0;        y: hp.h * 3 / 4 }
    PathLine { x: 0;        y: hp.h / 4 }
    PathLine { x: hp.w / 2; y: 0 }
  }

  Item {
    id: content
    anchors.fill: parent
    clip: !hv.fx                      // the fade layer bounds it with fx
    layer.enabled: hv.fx
    layer.effect: MultiEffect {
      maskEnabled: true
      maskSource: fadeMask
      maskThresholdMin: 0.5
      maskSpreadAtMin: 1.0
    }

    ListView {
      id: rows
      anchors.fill: parent
      model: hv._rows
      topMargin: hv.fade * 0.6
      // the last row's lower roof hangs below its delegate
      bottomMargin: hv.fade * 0.6 + hv._cellH - hv._rowStep
      // rows above the view still show their lower roof, so keep a couple alive
      cacheBuffer: hv._cellH * 3
      boundsBehavior: Flickable.StopAtBounds
      flickDeceleration: 3000
      maximumFlickVelocity: 12000
      keyNavigationEnabled: false
      highlightFollowsCurrentItem: false
      clip: false

      NumberAnimation { id: scrollAnim; target: rows; property: "contentY"; duration: 220; easing.type: Easing.OutCubic }

      // Faster wheel than Flickable's default: one notch = two rows, glided; notches that
      // arrive mid-glide add to the target so a quick spin covers many rows.
      // Only real touchpads use pixelDelta (2.5x): on Wayland Qt fills pixelDelta for
      // high-res mouse wheels too, which made mouse scrolling crawl.
      readonly property real _minY: originY - topMargin
      readonly property real _maxY: Math.max(_minY, contentHeight - height + bottomMargin + originY)
      property real _wheelTarget: 0
      NumberAnimation { id: wheelAnim; target: rows; property: "contentY"; duration: 160; easing.type: Easing.OutQuad }
      WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: function(ev) {
          if (ev.device.type === PointerDevice.TouchPad && ev.pixelDelta.y !== 0) {
            wheelAnim.stop()
            rows.contentY = Math.max(rows._minY, Math.min(rows._maxY, rows.contentY - ev.pixelDelta.y * 2.5))
            return
          }
          const dy = -ev.angleDelta.y / 120 * hv._rowStep * 2
          const from = wheelAnim.running ? rows._wheelTarget : rows.contentY
          rows._wheelTarget = Math.max(rows._minY, Math.min(rows._maxY, from + dy))
          scrollAnim.stop()
          wheelAnim.stop()
          wheelAnim.to = rows._wheelTarget
          wheelAnim.start()
        }
      }

      delegate: Item {
        id: row
        required property int index
        width: rows.width
        height: hv._rowStep
        // the selected hex scales over its neighbours, including the next row's
        z: Math.floor(hv.currentIndex / hv.columns) === index ? 2 : 1

        Repeater {
          model: hv.columns
          delegate: Item {
            id: cell
            required property int index
            readonly property int idx: row.index * hv.columns + index
            readonly property var m: (hv._rev >= 0 && hv.model && idx < hv.count) ? hv.model.get(idx) : null
            readonly property bool selected: hv.currentIndex === idx
            readonly property bool isCurrent: hv.isApplied(m)
            visible: m !== null
            opacity: hv.liftedIndex === idx ? 0 : 1
            x: (hv.width - hv.implicitWidth) / 2 + index * hv._cellW
               + (row.index % 2 ? hv._cellW / 2 : 0) + hv.gap / 2
            y: hv.gap / 2
            width: hv._hexW
            height: hv._hexH
            z: selected ? 2 : 1
            scale: selected ? 1.06 : 1.0
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            // backing tint: shows while loading, and fills the roofs without fx
            Shape {
              anchors.fill: parent
              HexPath {
                w: cell.width; h: cell.height
                fillColor: hv.colors ? hv.colors.alpha(hv.colors.surfaceContainerHigh, 0.9) : "#2a2a2b"
                strokeColor: "transparent"
              }
            }

            Image {
              id: img
              // fx: the full hex, masked; software: the band between the vertical sides
              x: 0
              y: hv.fx ? 0 : Math.round(cell.height / 4)
              width: cell.width
              height: hv.fx ? cell.height : cell.height - 2 * y
              source: cell.m && cell.m.thumb ? ImageService.fileUrl(cell.m.thumb) : ""
              fillMode: Image.PreserveAspectCrop
              asynchronous: true
              cache: false
              sourceSize.width: 480
              sourceSize.height: 270
              visible: !hv.fx
              layer.enabled: hv.fx
            }
            MultiEffect {
              visible: hv.fx
              anchors.fill: parent
              source: img
              maskEnabled: true
              maskSource: hexMask
              opacity: img.status === Image.Ready ? 1 : 0
              Behavior on opacity { NumberAnimation { duration: 200 } }
            }

            // outline: selected = primary, applied = tertiary, otherwise a faint edge
            Shape {
              anchors.fill: parent
              preferredRendererType: Shape.CurveRenderer
              HexPath {
                w: cell.width; h: cell.height
                fillColor: "transparent"
                strokeWidth: cell.selected ? 3 : (cell.isCurrent ? 2.5 : 1)
                strokeColor: !hv.colors ? (cell.selected || cell.isCurrent ? "#9499b2" : "#30ffffff")
                  : cell.selected ? hv.colors.primary
                  : cell.isCurrent ? hv.colors.alpha(hv.colors.tertiary, 0.9)
                  : hv.colors.alpha(hv.colors.surfaceText, 0.12)
                joinStyle: ShapePath.RoundJoin
              }
            }

            // badges sit in the rectangular band, clear of the roofs
            ThumbBadges {
              x: cell.width * 0.08
              y: cell.height * 0.25
              width: cell.width * 0.84
              height: cell.height * 0.5
              inset: 6
              colors: hv.colors
              kind: hv.kindOf(cell.m)
              favourite: hv.isFavourite(cell.m)
              applied: cell.isCurrent
            }

            MouseArea {
              id: cellMouse
              objectName: "card-" + idx   // WallView.cardRect() finds it
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              acceptedButtons: Qt.LeftButton | Qt.RightButton
              // only the hexagon is hot, so overlapping roofs hand over cleanly
              containmentMask: QtObject {
                function contains(p: point): bool {
                  const hw = cellMouse.width / 2, hh = cellMouse.height / 2
                  const dx = Math.abs(p.x - hw), dy = Math.abs(p.y - hh)
                  return dx <= hw && dy <= hh - hh / 2 * dx / hw
                }
              }
              onContainsMouseChanged: if (containsMouse) hv.hoverSelect(cellMouse, cellMouse.mouseX, cellMouse.mouseY, cell.idx)
              onPositionChanged: function(mouse) { hv.hoverSelect(cellMouse, mouse.x, mouse.y, cell.idx) }
              onClicked: function(mouse) { hv.click(cellMouse, mouse, cell.idx) }
            }
          }
        }
      }
    }
  }

  // vertical alpha mask: transparent -> opaque over `fade` px at both ends
  Item {
    id: fadeMask
    anchors.fill: parent
    layer.enabled: true
    visible: false
    Rectangle {
      anchors.fill: parent
      gradient: Gradient {
        GradientStop { position: 0.0; color: "transparent" }
        GradientStop { position: Math.min(0.45, hv.fade / Math.max(1, hv.height)); color: "white" }
        GradientStop { position: Math.max(0.55, 1 - hv.fade / Math.max(1, hv.height)); color: "white" }
        GradientStop { position: 1.0; color: "transparent" }
      }
    }
  }
}
