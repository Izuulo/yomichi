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
    implicitWidth: 360
    implicitHeight: col.implicitHeight
    Component.onCompleted: Display.refresh()
    // label: settings.json "monitorNames" (connector -> label), else the screen's model, else ddcutil's name
    function nice(m) {
        const s = Quickshell.screens.find(s => s.name === m.connector)
        return (Config.settings.monitorNames || {})[m.connector] || (s && s.model) || m.name
    }

    Column {
        id: col
        width: parent.width
        spacing: 8
        Header { width: parent.width; title: "Display"; subtitle: Display.monitors.length ? "" : "Reading monitors…" }
        Repeater {
            model: Display.monitors
            BigSlider {
                required property var modelData
                width: col.width
                glyph: 0xF00DF
                text: root.nice(modelData)
                from: 0; to: modelData.max; step: 5
                value: modelData.value
                suffix: Math.round(value / modelData.max * 100) + "%"
                onMoved: v => Display.setBrightness(modelData.bus, v)
            }
        }
        Row {
            width: parent.width
            spacing: 8
            topPadding: 4
            Tile { width: (parent.width - 8) / 2; glyph: 0xF0E08; title: "Mono"; subtitle: "Theme"; on: Display.themeMode === "mono"; onClicked: Display.setTheme("mono") }
            Tile { width: (parent.width - 8) / 2; glyph: 0xF03E; title: "Wallpaper"; subtitle: "Theme"; on: Display.themeMode === "wallpaper"; onClicked: Display.setTheme("wallpaper") }
        }
        Item { width: 1; height: 2 }
    }
}
