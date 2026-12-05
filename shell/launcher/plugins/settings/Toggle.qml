// An on/off switch. Emits toggled(); the owner flips and saves the setting.
import QtQuick

Rectangle {
    id: t
    property var c: ({})
    property bool checked: false
    signal toggled()
    width: 40
    height: 22
    radius: 11
    color: checked ? (c.primary || "white") : Qt.alpha(c.outline || "#888", 0.4)
    Rectangle {
        y: 3
        x: t.checked ? t.width - width - 3 : 3
        width: 16; height: 16; radius: 8
        color: t.checked ? (t.c.on_primary || "black") : (t.c.on_surface || "white")
        Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    }
    MouseArea { anchors.fill: parent; onClicked: t.toggled() }
}
