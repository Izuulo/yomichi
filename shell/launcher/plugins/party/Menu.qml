// The game menu right of the `:` field: Team, Bag, Dex, Map and Battle, with the wallet, eggs and route below. A click opens the party face on that tab; Ctrl+1…5 does the same (Bar.qml).
import QtQuick
import "../../core"
import "routes.js" as Routes

Item {
    id: menu
    required property var api
    property var st: null
    readonly property var c: api.colors
    // tab: the face's arg; ready: the face has that tab yet
    readonly property var items: [
        { label: "Team",   glyph: 0xF0849, arg: "team",   ready: true },
        { label: "Bag",    glyph: 0xF0E10, arg: "bag",    ready: true },
        { label: "Dex",    glyph: 0xF05DA, arg: "dex",    ready: true },
        { label: "Map",    glyph: 0xF034D, arg: "map",    ready: true },
        { label: "Battle", glyph: 0xF0787, arg: "battle", ready: true }
    ]
    function openTab(i) {
        const it = items[i]
        if (!it || !it.ready) return false
        api.openFace("party", it.arg)
        return true
    }
    readonly property string status: {
        if (!st) return "Choose your first Pokémon"
        const parts = ["₽ " + (st.wallet || 0).toLocaleString(Qt.locale("en_US"), "f", 0)]
        const eggs = (st.eggs || []).length
        if (eggs) parts.push(eggs + (eggs === 1 ? " egg" : " eggs"))
        const r = Routes.route(st.route || "meadow")
        parts.push(r ? r.name : st.route)
        if ((st.badges || []).length) parts.push(st.badges.length + " \u{F0987}")
        return parts.join("  ·  ")
    }

    Column {
        anchors.centerIn: parent
        spacing: 4
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 2
            Repeater {
                model: menu.items
                Rectangle {
                    required property var modelData
                    required property int index
                    width: 48; height: 42; radius: 9
                    color: p.containsMouse && modelData.ready ? Qt.alpha(menu.c.on_surface, 0.10) : "transparent"
                    opacity: modelData.ready ? 1 : 0.38
                    Column {
                        anchors.centerIn: parent
                        spacing: 1
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: String.fromCodePoint(modelData.glyph)
                            font.family: menu.api.monoFont
                            font.pixelSize: 18
                            color: menu.c.primary
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.label
                            font.family: menu.api.font
                            font.pixelSize: 10
                            color: menu.c.on_surface_variant
                        }
                    }
                    Press { id: p; enabled: modelData.ready; onClicked: menu.openTab(index) }
                }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: menu.status
            font.family: menu.api.font
            font.pixelSize: 11
            color: menu.c.on_surface_variant
        }
    }
}
