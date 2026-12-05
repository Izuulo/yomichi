// Display dropdown: hardware brightness per monitor (DDC/CI via ddcutil; read when opened) and the theme mode.
import QtQuick
import Quickshell
import qs.services
import qs.core

Item {
    id: root
    property string screenName: ""
    property string arg: ""
    readonly property var c: Config.colors
    implicitWidth: 340
    implicitHeight: col.implicitHeight
    Component.onCompleted: Display.refresh()
    function nice(m) { return m.connector === "DP-3" ? "ASUS" : m.connector === "DP-1" ? "LG" : m.name }

    Column {
        id: col
        width: parent.width
        spacing: 8
        Header { width: parent.width; title: "Display"; subtitle: Display.monitors.length ? "" : "Reading monitors…" }
        Section { text: "Brightness" }
        Repeater {
            model: Display.monitors
            Column {
                id: mon
                required property var modelData
                width: col.width
                spacing: 4
                Label { x: 4; text: root.nice(mon.modelData) + "  ·  " + mon.modelData.name; size: 12; font.weight: Font.Normal; color: root.c.on_surface_variant }
                Row {
                    spacing: 8
                    Label { anchors.verticalCenter: parent.verticalCenter; text: String.fromCodePoint(0xF00DE); size: 15; color: root.c.on_surface_variant; width: 22; horizontalAlignment: Text.AlignHCenter }
                    Slider {
                        anchors.verticalCenter: parent.verticalCenter
                        width: col.width - 30
                        from: 0; to: mon.modelData.max; step: 5
                        value: mon.modelData.value
                        suffix: Math.round(value / mon.modelData.max * 100) + "%"
                        onMoved: v => Display.setBrightness(mon.modelData.bus, v)
                    }
                }
            }
        }
        Section { text: "Theme" }
        Row {
            spacing: 6
            Btn { text: "Mono"; glyph: 0xF0E08; checked: Display.themeMode === "mono"; onClicked: Display.setTheme("mono") }
            Btn { text: "From wallpaper"; glyph: 0xF03E; checked: Display.themeMode === "wallpaper"; onClicked: Display.setTheme("wallpaper") }
        }
        Item { width: 1; height: 2 }
    }
}
