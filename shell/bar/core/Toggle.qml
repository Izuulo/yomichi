// An on/off switch. Emits toggled(); the owner flips and saves the setting.
import QtQuick
import qs.services


Rectangle {
    id: t
    property var c: Config.colors
    property bool checked: false
    signal toggled()
    width: 40
    height: 22
    radius: 11
    color: checked ? (c.primary || "white") : Qt.alpha(c.outline || "#888", press.containsMouse ? 0.6 : 0.4)
    Behavior on color { ColorAnimation { duration: 140 } }
    onCheckedChanged: press.pulse()
    Rectangle {
        y: 3
        x: t.checked ? t.width - width - 3 : 3
        width: 16; height: 16; radius: 8
        color: t.checked ? (t.c.on_primary || "black") : (t.c.on_surface || "white")
        Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2 } }
    }
    Press { id: press; hoverScale: 1.08; pressScale: 0.88; onClicked: t.toggled() }
}
