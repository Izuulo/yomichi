// The Bag tab: the wallet, the eggs being carried (with how far each has walked), a running Lure, and the shop.
// ↑/↓ pick an item, Enter buys one, Shift+Enter five. Every purchase goes through the Provider ("buy").
import QtQuick
import "shop.js" as Shop
import "dex.js" as Dex

Item {
    id: bag
    property var api: null
    property var pv: null
    signal said(string err)
    readonly property var c: api ? api.colors : ({})
    readonly property string font: api ? api.font : ""
    readonly property var st: pv ? pv.state : null
    readonly property var items: Object.keys(Shop.ITEMS)
    property int sel: 0
    readonly property string cur: items[sel] || ""

    function handleKey(k, shift) {
        if (k === Qt.Key_Up) { sel = Math.max(0, sel - 1); list.positionViewAtIndex(sel, ListView.Contain); return true }
        if (k === Qt.Key_Down) { sel = Math.min(items.length - 1, sel + 1); list.positionViewAtIndex(sel, ListView.Contain); return true }
        if (k === Qt.Key_Return || k === Qt.Key_Enter) { buy(shift ? 5 : 1); return true }
        return false
    }
    function buy(n) {
        const err = pv.act("buy", cur, n)
        said(err || "Bought " + n + " × " + Shop.ITEMS[cur].name)
    }
    // ticks the lure countdown
    property double now: Date.now()
    Timer { interval: 30000; running: bag.visible; repeat: true; onTriggered: bag.now = Date.now() }

    // ---- left: wallet, eggs, lure ----
    Column {
        id: left
        width: 250
        spacing: 12
        Text {
            text: bag.pv ? bag.pv.money(bag.st ? bag.st.wallet : 0) : ""
            font.family: bag.font
            font.pixelSize: 26
            font.weight: Font.DemiBold
            color: bag.c.on_surface || "#e2e2e9"
        }
        Text {
            visible: !!bag.st && bag.st.lureUntil > bag.now
            text: "Lure on: " + Math.ceil(((bag.st ? bag.st.lureUntil : 0) - bag.now) / 60000) + " min left"
            font.family: bag.font
            font.pixelSize: 12
            color: bag.c.tertiary || "#d8bde3"
        }
        Text {
            text: "Eggs " + (bag.st ? bag.st.eggs.length : 0) + " / " + Shop.EGG_MAX
            font.family: bag.font
            font.pixelSize: 13
            font.weight: Font.DemiBold
            color: bag.c.on_surface_variant || "#c3c6cf"
        }
        Repeater {
            model: bag.st ? bag.st.eggs : []
            Row {
                required property var modelData
                spacing: 10
                Text {
                    text: "🥚"
                    font.pixelSize: 22
                    SequentialAnimation on rotation {
                        running: modelData.steps / modelData.need >= 0.9 && bag.visible
                        loops: Animation.Infinite
                        NumberAnimation { to: -12; duration: 160 }
                        NumberAnimation { to: 12; duration: 320 }
                        NumberAnimation { to: 0; duration: 160 }
                        PauseAnimation { duration: 1400 }
                    }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Rectangle {
                        width: 180; height: 6; radius: 3
                        color: Qt.alpha(bag.c.outline || "#8d9199", 0.25)
                        Rectangle {
                            width: parent.width * Math.min(1, modelData.steps / modelData.need)
                            height: parent.height; radius: 3
                            color: bag.c.primary || "#aec9eb"
                        }
                    }
                    Text {
                        text: modelData.steps / modelData.need >= 0.9 ? "It's moving! Almost there"
                              : Math.round(100 * modelData.steps / modelData.need) + "% · " + (modelData.need - modelData.steps).toLocaleString(Qt.locale("en_US"), "f", 0) + " steps to go"
                        font.family: bag.font
                        font.pixelSize: 11
                        color: bag.c.on_surface_variant || "#c3c6cf"
                    }
                }
            }
        }
        Text {
            visible: !!bag.st && !bag.st.eggs.length
            width: parent.width
            wrapMode: Text.WordWrap
            text: "No eggs. Wins sometimes find one, or buy one here. The team hatches them by walking."
            font.family: bag.font
            font.pixelSize: 12
            color: bag.c.on_surface_variant || "#c3c6cf"
        }
    }
    Rectangle { x: left.width + 12; width: 1; height: parent.height; color: Qt.alpha(bag.c.outline || "#8d9199", 0.25) }

    // ---- right: the shop ----
    ListView {
        id: list
        x: left.width + 28
        width: parent.width - x
        height: parent.height
        clip: true
        model: bag.items
        currentIndex: bag.sel
        highlightMoveDuration: 0
        boundsBehavior: Flickable.StopAtBounds
        delegate: Rectangle {
            id: row
            required property string modelData
            required property int index
            readonly property var it: Shop.ITEMS[modelData]
            readonly property bool on: bag.sel === index
            readonly property int have: bag.st && bag.st.bag[modelData] ? bag.st.bag[modelData] : 0
            width: ListView.view.width - 8
            height: 34
            radius: 10
            color: on ? Qt.alpha(bag.c.primary || "#aec9eb", 0.18) : "transparent"
            Text {
                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                text: row.it.name
                font.family: bag.font
                font.pixelSize: 13
                font.weight: row.on ? Font.DemiBold : Font.Normal
                color: bag.c.on_surface || "#e2e2e9"
            }
            Text {
                anchors { right: price.left; rightMargin: 18; verticalCenter: parent.verticalCenter }
                visible: row.have > 0
                text: "× " + row.have
                font.family: bag.font
                font.pixelSize: 12
                color: bag.c.on_surface_variant || "#c3c6cf"
            }
            Text {
                id: price
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                text: bag.pv ? bag.pv.money(row.it.price) : ""
                font.family: bag.font
                font.pixelSize: 12
                color: bag.st && bag.st.wallet >= row.it.price ? (bag.c.primary || "#aec9eb") : Qt.alpha(bag.c.on_surface_variant || "#c3c6cf", 0.5)
            }
            MouseArea {
                anchors.fill: parent
                onClicked: bag.sel = row.index
                onDoubleClicked: { bag.sel = row.index; bag.buy(1) }
            }
        }
    }
    readonly property string info: {
        const it = Shop.ITEMS[cur]
        if (!it) return ""
        if (it.kind === "ball") return it.name + ": catches " + (it.mult === 1 ? "as usual" : it.mult + "× as well") + (cur === "poke" ? "" : ", used on new species first")
        if (it.kind === "candy") return "Rare Candy: C on a team card gives it a level"
        if (it.kind === "lure") return "Lure: twice the encounters for an hour"
        if (it.kind === "egg") return "Egg: a Pokémon from the routes you can walk"
        return it.name + ": evolves some Pokémon (Enter on the card)"
    }
}
