// One desktop's windows, spread out. OverviewWindow keeps two of these so switching desktops slides
// the old one out and the new one in (like Ctrl+←/→ in macOS Mission Control).
import QtQuick

Item {
    id: spread
    required property var win
    property int wsId: -1
    readonly property var wins: wsId > 0 ? win.windowsOn(wsId) : []
    readonly property var slots: win.layout(wins)

    width: win.width
    height: win.height

    Repeater {
        model: spread.wins
        WindowThumb {
            required property var modelData
            required property int index
            toplevel: modelData
            win: spread.win
            from: spread.win.geom(modelData)
            to: spread.slots[index] ?? spread.win.geom(modelData)
        }
    }

    Text {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: spread.win.stripH / 2
        visible: spread.wsId > 0 && spread.wins.length === 0
        opacity: 0.6 * spread.win.p
        text: "empty desktop"
        color: spread.win.c.on_surface_variant
        font.family: "JetBrainsMono Nerd Font"
        font.pixelSize: 18
    }
}
