// The Map tab: the eight routes, the one the team walks marked, locked ones dimmed with the badges they need.
// ↑/↓ pick, Enter walks there, R cycles the catch rule (new species only, always, never).
import QtQuick
import "routes.js" as Routes

Item {
    id: map
    property var api: null
    property var pv: null
    signal said(string err)
    readonly property var c: api ? api.colors : ({})
    readonly property string font: api ? api.font : ""
    readonly property var st: pv ? pv.state : null
    readonly property var dex: pv ? pv.dex : ({})
    property int sel: Math.max(0, Routes.ROUTES.findIndex(r => st && r.id === st.route))
    readonly property var cur: Routes.ROUTES[sel]
    readonly property var ruleText: ({ new: "new species only", always: "everything", off: "nothing" })

    function handleKey(k, shift, plain) {
        if (k === Qt.Key_Up) { sel = Math.max(0, sel - 1); return true }
        if (k === Qt.Key_Down) { sel = Math.min(Routes.ROUTES.length - 1, sel + 1); return true }
        if (k === Qt.Key_Return || k === Qt.Key_Enter) { go(); return true }
        if (plain && k === Qt.Key_R) {
            const rules = pv.catchRules
            const next = rules[(rules.indexOf(st.catchRule) + 1) % rules.length]
            said(pv.act("catchRule", next) || "Catching " + ruleText[next])
            return true
        }
        return false
    }
    function go() {
        if (st.route === cur.id) return
        said(pv.act("route", cur.id) || "The team walks to the " + cur.name)
    }
    // the selected route's wild Pokémon, and how many of them have been seen
    readonly property var pool: cur ? Routes.pool(dex, cur.id) : []
    readonly property int seenHere: st ? pool.filter(p => st.seen.indexOf(p.id) >= 0).length : 0

    Column {
        id: list
        width: 330
        spacing: 4
        Repeater {
            model: Routes.ROUTES
            Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property bool open: !!map.st && modelData.badges <= map.st.badges.length
                readonly property bool here: !!map.st && map.st.route === modelData.id
                readonly property bool on: map.sel === index
                width: list.width - 8
                height: 44
                radius: 10
                color: on ? Qt.alpha(map.c.primary || "#aec9eb", 0.18) : "transparent"
                opacity: open ? 1 : 0.45
                Text {
                    id: mark
                    anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                    width: 20
                    text: row.here ? "\u{F034E}" : row.open ? "" : "\u{F033E}"
                    font.family: map.api ? map.api.monoFont : ""
                    font.pixelSize: 15
                    color: row.here ? (map.c.primary || "#aec9eb") : (map.c.on_surface_variant || "#c3c6cf")
                }
                Column {
                    anchors { left: mark.right; leftMargin: 8; verticalCenter: parent.verticalCenter }
                    Text {
                        text: row.modelData.name
                        font.family: map.font
                        font.pixelSize: 14
                        font.weight: row.on || row.here ? Font.DemiBold : Font.Normal
                        color: map.c.on_surface || "#e2e2e9"
                    }
                    Text {
                        text: row.open ? "Lv " + row.modelData.lo + "–" + row.modelData.hi
                                       : "Needs " + row.modelData.badges + (row.modelData.badges === 1 ? " badge" : " badges")
                        font.family: map.font
                        font.pixelSize: 11
                        color: map.c.on_surface_variant || "#c3c6cf"
                    }
                }
                TypePills {
                    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    types: row.modelData.types
                    font: map.font
                    size: 9
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: map.sel = row.index
                    onDoubleClicked: { map.sel = row.index; map.go() }
                }
            }
        }
    }
    Rectangle { x: list.width + 8; width: 1; height: parent.height; color: Qt.alpha(map.c.outline || "#8d9199", 0.25) }

    Column {
        x: list.width + 24
        width: parent.width - x
        spacing: 10
        Text {
            text: map.cur ? map.cur.name : ""
            font.family: map.font
            font.pixelSize: 20
            font.weight: Font.DemiBold
            color: map.c.on_surface || "#e2e2e9"
        }
        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            text: !map.cur ? "" : map.st && map.st.route === map.cur.id ? "Your team walks here now."
                  : map.cur.badges <= (map.st ? map.st.badges.length : 0) ? "Enter: walk here."
                  : "Win " + map.cur.badges + (map.cur.badges === 1 ? " badge" : " badges") + " at the gyms (Battle tab) to open it."
            font.family: map.font
            font.pixelSize: 13
            color: map.c.on_surface_variant || "#c3c6cf"
        }
        Text {
            text: map.seenHere + " of " + map.pool.length + " wild Pokémon seen here"
            font.family: map.font
            font.pixelSize: 12
            color: map.c.on_surface_variant || "#c3c6cf"
        }
        Flow {
            width: parent.width
            spacing: 2
            Repeater {
                model: map.pool.filter(p => map.st && map.st.seen.indexOf(p.id) >= 0).slice(0, 40)
                PokeSprite {
                    required property var modelData
                    width: 36; height: 36
                    cache: map.pv ? map.pv.cache : ""
                    species: modelData.id
                    playing: false
                }
            }
        }
        Item { width: 1; height: 6 }
        Text {
            text: "Catching: " + (map.st ? map.ruleText[map.st.catchRule] : "") + "  ·  R changes it"
            font.family: map.font
            font.pixelSize: 12
            font.weight: Font.DemiBold
            color: map.c.tertiary || "#d8bde3"
        }
        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            visible: !!map.st && map.st.route === "summit" && map.st.badges.length >= 8
            text: "With all eight badges, legendary Pokémon walk the Summit."
            font.family: map.font
            font.pixelSize: 12
            color: map.c.on_surface_variant || "#c3c6cf"
        }
    }
}
