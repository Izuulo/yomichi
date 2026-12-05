// A small rounded button: glyph and/or text. `filled` for the primary action.
import QtQuick
import qs.services

Rectangle {
    id: b
    property int glyph: 0
    property string text: ""
    property bool filled: false
    property bool checked: false
    property string tip: ""
    signal clicked()
    readonly property var c: Config.colors
    implicitHeight: 30
    implicitWidth: Math.max(30, lbl.implicitWidth + (text ? 22 : 12))
    radius: 9
    color: filled || checked ? c.primary : press.containsMouse ? Qt.alpha(c.surface_container_high, 0.95) : Qt.alpha(c.surface_container, 0.8)
    border.width: filled || checked ? 0 : 1
    border.color: Qt.alpha(c.outline, 0.3)
    Behavior on color { ColorAnimation { duration: 110 } }
    Label {
        id: lbl
        anchors.centerIn: parent
        text: (b.glyph ? String.fromCodePoint(b.glyph) : "") + (b.glyph && b.text ? "  " : "") + b.text
        size: b.text ? 12 : 15
        color: b.filled || b.checked ? b.c.on_primary : b.c.on_surface
    }
    Press { id: press; hoverScale: 1.04; pressScale: 0.92; onClicked: b.clicked() }
}
