// A round icon-only button. `checked` fills it with the accent; `tip` shows under the cursor's row as a tooltip.
import QtQuick
import qs.services

Rectangle {
    id: b
    property int glyph: 0
    property bool checked: false
    property bool danger: false
    property string tip: ""
    property real glyphSize: height * 0.45
    signal clicked()
    readonly property var c: Config.colors
    implicitWidth: 36; implicitHeight: 36
    radius: height / 2
    color: checked ? c.primary : m.containsMouse ? Qt.alpha(danger ? c.error : c.on_surface, 0.14) : Qt.alpha(c.on_surface, 0.07)
    Behavior on color { ColorAnimation { duration: 120 } }
    scale: m.pressed ? 0.9 : 1
    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
    Label { anchors.centerIn: parent; text: b.glyph ? String.fromCodePoint(b.glyph) : ""; size: b.glyphSize; color: b.checked ? b.c.on_primary : b.danger && m.containsMouse ? b.c.error : b.c.on_surface }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
    Tip { show: m.containsMouse && !!b.tip; text: b.tip }
}
