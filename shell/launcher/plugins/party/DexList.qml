// The Pokédex tab: every downloaded species (or the matches for `filter`) on the left, the preview of the current
// one on the right. `joinableOnly` keeps first-of-chain species (choosing the first Pokémon). Once a game runs,
// species not seen on a route yet are a silhouette and "???"; caught ones get a dot, seen ones a ring and a price.
import QtQuick
import QtQuick.Effects
import "../../core"
import "dex.js" as Dex

Item {
    id: dl
    property var api: null
    property var party: null
    property string filter: ""
    property bool joinableOnly: false
    property int startAt: 0                   // a species to select first
    signal activated(int species)
    readonly property var c: api ? api.colors : ({})
    readonly property string font: api ? api.font : ""
    readonly property var dex: party ? party.dex : ({})
    readonly property var owned: party && party.state ? party.state.caught : []
    readonly property var seen: party && party.state ? party.state.seen : []
    readonly property bool playing: !!(party && party.state)        // a game runs: unseen species stay hidden
    function known(id) { return !playing || seen.indexOf(id) >= 0 || owned.indexOf(id) >= 0 }
    property var price: id => 0                                      // set by the face (shop.js speciesPrice)
    readonly property var ids: filter.trim() ? Dex.search(dex, filter, 1025, joinableOnly).map(r => r.id)
                                             : Dex.ids(dex).filter(id => !joinableOnly || Dex.canJoin(dex, id))
    readonly property int current: list.currentIndex >= 0 && list.currentIndex < ids.length ? ids[list.currentIndex] : 0
    onIdsChanged: {
        // nothing asked for: the first species seen but not caught yet (the one to buy), else the top
        const i = startAt ? ids.indexOf(startAt) : playing ? ids.findIndex(id => seen.indexOf(id) >= 0 && owned.indexOf(id) < 0) : -1
        list.currentIndex = i >= 0 ? i : 0
        list.positionViewAtIndex(list.currentIndex, ListView.Center)
    }
    function move(d) {
        if (!ids.length) return
        list.currentIndex = Math.max(0, Math.min(ids.length - 1, list.currentIndex + d))
        startAt = current
    }

    ListView {
        id: list
        width: 330
        height: parent.height
        clip: true
        model: dl.ids
        highlightMoveDuration: 0
        boundsBehavior: Flickable.StopAtBounds
        delegate: Rectangle {
            id: row
            required property int modelData
            required property int index
            readonly property bool cur: ListView.isCurrentItem
            width: ListView.view.width - 8
            height: 40
            radius: 10
            color: cur ? Qt.alpha(dl.c.primary || "#aec9eb", 0.18) : rp.containsMouse ? Qt.alpha(dl.c.surface_container_high || "#272a2f", 0.8) : "transparent"
            Row {
                anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                spacing: 8
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 38
                    text: Dex.number(row.modelData)
                    font.family: dl.api ? dl.api.monoFont : ""
                    font.pixelSize: 11
                    color: dl.c.on_surface_variant || "#c3c6cf"
                }
                PokeSprite {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32; height: 32
                    cache: dl.party ? dl.party.cache : ""
                    species: row.modelData
                    playing: row.cur && dl.known(row.modelData)
                    glyphColor: dl.c.on_surface_variant || "#888888"
                    layer.enabled: !dl.known(row.modelData)
                    layer.effect: MultiEffect { brightness: -1; opacity: 0.55 }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 120
                    elide: Text.ElideRight
                    text: dl.known(row.modelData) ? Dex.name(dl.dex, row.modelData) : "???"
                    font.family: dl.font
                    font.pixelSize: 13
                    font.weight: row.cur ? Font.DemiBold : Font.Normal
                    color: dl.c.on_surface || "#e2e2e9"
                }
                TypePills {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: dl.known(row.modelData)
                    types: dl.dex[row.modelData] ? dl.dex[row.modelData].types : []
                    font: dl.font
                    size: 9
                }
            }
            Text {
                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                readonly property bool got: dl.owned.indexOf(row.modelData) >= 0
                visible: got || (dl.playing && dl.seen.indexOf(row.modelData) >= 0)
                text: got ? "●" : "○"
                font.pixelSize: 10
                color: dl.c.primary || "#aec9eb"
            }
            Press {
                id: rp
                hoverScale: 1
                pressScale: 0.98
                onClicked: { list.currentIndex = row.index; dl.startAt = row.modelData }
                onDoubleClicked: dl.activated(row.modelData)
            }
        }
    }
    Text {
        anchors.centerIn: list
        visible: !dl.ids.length
        text: dl.filter ? "No Pokémon called “" + dl.filter + "”" : ""
        font.family: dl.font
        font.pixelSize: 13
        color: dl.c.on_surface_variant || "#c3c6cf"
    }
    Rectangle { x: list.width + 8; width: 1; height: parent.height; color: Qt.alpha(dl.c.outline || "#8d9199", 0.25) }
    Preview {
        x: list.width + 24
        width: parent.width - x
        height: parent.height
        visible: !dl.current || dl.known(dl.current)
        api: dl.api
        entry: dl.current ? { species: dl.current } : null
        joinHint: !dl.playing ? "Enter adds it"
                : dl.price(dl.current) ? "Enter buys it for ₽ " + dl.price(dl.current).toLocaleString(Qt.locale("en_US"), "f", 0)
                : dl.dex[dl.current] && (dl.dex[dl.current].legendary || dl.dex[dl.current].mythical) ? "Legendary: only met on the Summit"
                : "Can't be bought"
    }
    Text {
        x: list.width + 24
        width: parent.width - x
        anchors.verticalCenter: parent.verticalCenter
        visible: dl.current && !dl.known(dl.current)
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: "Not seen yet.\nWalk the routes on the Map to meet it."
        font.family: dl.font
        font.pixelSize: 14
        color: dl.c.on_surface_variant || "#c3c6cf"
    }
}
