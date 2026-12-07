import QtQuick
import QtQuick.Effects

// Layer effect for a horizontal strip: towards each end the strip first goes out of focus
// (a blurred copy takes over from the sharp one), then fades to transparent.
//   layer.enabled: fx;  layer.effect: EdgeFade { fade: 200 }
// GPU only: on the software renderer callers leave the layer off and clip instead.
Item {
  id: ef

  property var source                      // set by the layer
  property real fade: 200                  // px from each end where the strip softens
  property real blurAmount: 1.0
  property int blurMax: 40

  readonly property real _f: Math.min(0.4, fade / Math.max(1, width))

  // blurred copy: in from the very edge, gone where the sharp copy is fully in
  MultiEffect {
    anchors.fill: parent
    source: ef.source
    autoPaddingEnabled: false
    blurEnabled: true
    blur: ef.blurAmount
    blurMax: ef.blurMax
    maskEnabled: true
    maskSource: blurMask
    maskThresholdMin: 0.5
    maskSpreadAtMin: 1.0
  }
  // sharp copy: only once past the soft zone
  MultiEffect {
    anchors.fill: parent
    source: ef.source
    autoPaddingEnabled: false
    maskEnabled: true
    maskSource: sharpMask
    maskThresholdMin: 0.5
    maskSpreadAtMin: 1.0
  }

  Item {
    id: blurMask
    anchors.fill: parent
    layer.enabled: true
    visible: false
    Rectangle {
      anchors.fill: parent
      gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0.0; color: "transparent" }
        GradientStop { position: ef._f * 0.55; color: "white" }
        GradientStop { position: ef._f * 1.05; color: "transparent" }
        GradientStop { position: 1 - ef._f * 1.05; color: "transparent" }
        GradientStop { position: 1 - ef._f * 0.55; color: "white" }
        GradientStop { position: 1.0; color: "transparent" }
      }
    }
  }
  Item {
    id: sharpMask
    anchors.fill: parent
    layer.enabled: true
    visible: false
    Rectangle {
      anchors.fill: parent
      gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: ef._f * 0.4; color: "transparent" }
        GradientStop { position: ef._f; color: "white" }
        GradientStop { position: 1 - ef._f; color: "white" }
        GradientStop { position: 1 - ef._f * 0.4; color: "transparent" }
      }
    }
  }
}
