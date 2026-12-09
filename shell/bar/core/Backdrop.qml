// The bar's glass: bar strip, screen frame and the open panel as one filled path (lib/shape.js), so the panel melts out
// of the bar with concave fillets and nothing has a seam. A hairline traces where the glass meets the desktop.
// Hyprland blurs behind it (layer rule `menubar`, ignore_alpha 0.3).
import QtQuick
import QtQuick.Shapes
import qs.services
import "../lib/shape.js" as Outline

Shape {
    id: s
    required property var geo   // see lib/shape.js
    readonly property real glass: Config.settings.bar ? Config.settings.bar.glass : 0.82
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        fillColor: Qt.alpha(Config.colors.surface, s.glass)
        fillRule: ShapePath.OddEvenFill
        strokeWidth: -1
        PathSvg { path: Outline.outline(s.geo) }
    }
    ShapePath {
        fillColor: "transparent"
        // pills style: the same outline as the other pills (none when they have none), so the open one doesn't stand out
        readonly property bool outlined: !Config.settings.bar || Config.settings.bar.outline
        strokeColor: s.geo.style !== "pills" ? Qt.alpha(Config.colors.on_surface, 0.08)
                   : outlined ? Qt.alpha(Config.colors.primary, 0.45) : "transparent"
        strokeWidth: 1
        PathSvg { path: Outline.edge(s.geo) }
    }
}
