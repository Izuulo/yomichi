// The summary page of one Pokémon, over the whole face. Pages: Info (sprite, species, XP, nature, where it was met,
// the evolution line) and Stats (the six stats with base bar, IVs and EVs). Moves come with milestone B.
// Keys (Face calls handleKey): Tab / Shift+Tab pages, ←/→ the previous/next Pokémon of `list`, Esc closes.
// See docs/specs/2026-12-06-party-box-design.md, "Summary" and "Met".
import QtQuick
import "dex.js" as Dex
import "party.js" as Party
import "routes.js" as Routes
import "stats.js" as Stats

FocusScope {
    id: sum
    anchors.fill: parent
    property var api: null
    property var dex: ({})
    property string cache: ""
    property var c: api ? api.colors : ({})
    property string font: api ? api.font : ""
    property var list: []              // the members it was opened on (team, or a box in slot order without gaps)
    property int index: 0
    property int page: 0               // 0 Info, 1 Stats
    readonly property int pages: 2
    readonly property var member: list && index >= 0 && index < list.length ? list[index] : null
    readonly property int species: member ? member.species : 0
    readonly property var info: species && dex && dex[species] ? dex[species] : null
    readonly property var stats: member ? Stats.all(member, dex) : null
    signal closed()

    function handleKey(event) {
        const k = event.key
        if (k === Qt.Key_Backtab || (k === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier))) {
            page = (page + pages - 1) % pages; return true
        }
        if (k === Qt.Key_Tab) { page = (page + 1) % pages; return true }
        if (k === Qt.Key_Left || k === Qt.Key_Right) {
            const n = list ? list.length : 0
            if (n > 0) index = (index + (k === Qt.Key_Left ? n - 1 : 1)) % n
            return true
        }
        if (k === Qt.Key_Escape) { closed(); return true }
        return false
    }
    Keys.onPressed: event => { event.accepted = handleKey(event) }

    // ---- texts ----
    function lineText() {
        const stages = Dex.line(dex, species)
        if (stages.length < 2) return "Doesn't evolve"
        // "Pichu → Pikachu Lv 20 (friendship) → Raichu Lv 30 (Thunder Stone)"; a stage of many branches lists names only.
        return stages.map((st, i) => !i ? Dex.name(dex, st[0].id)
                          : st.length > 3 ? st.map(s => Dex.name(dex, s.id)).join(", ")
                          : st.map(s => Dex.name(dex, s.id) + " " + Dex.howText(s)).join(" / ")).join("  →  ")
    }
    function headText() {
        if (!member) return ""
        return Dex.number(species) + " · " + Dex.name(dex, species) + (info && info.genus ? " · " + info.genus : "")
    }
    function xpText() {
        if (!member) return ""
        if (member.level >= 100) return "Top level"
        return member.xp + " / " + Party.levelCost(member.level) + " XP to Lv " + (member.level + 1)
    }
    function xpFrac() {
        if (!member || member.level >= 100) return 1
        const need = Party.levelCost(member.level)
        return need > 0 ? Math.max(0, Math.min(1, member.xp / need)) : 0
    }
    function natureText() {
        if (!member) return ""
        const e = Stats.natureEffect(member.nature)
        if (!e.up) return member.nature + " · no stat changes"
        return member.nature + " · +" + Stats.NAMES[e.up] + " −" + Stats.NAMES[e.down]
    }
    function routeName(id) {
        const r = Routes.route(id)
        return r ? r.name : String(id || "a route")
    }
    function metText() {
        if (!member) return ""
        const m = member.met
        if (!m || !m.how) return "Joined " + member.joined + " · met before records"
        let t
        if (m.how === "caught") t = "Caught on " + routeName(m.route) + " at Lv " + m.level
        else if (m.how === "hatched") t = "Hatched on " + routeName(m.route)
        else if (m.how === "bought") t = "Bought at the Pokémart at Lv " + m.level
        else if (m.how === "starter") t = "Your first Pokémon"
        else if (m.how === "joined") t = "Joined your team at Lv " + m.level
        else if (m.how === "cheat") t = "Given by a test cheat"
        else t = "Joined your team"
        return t + " · " + (m.date || member.joined)
    }
    function total(o) {
        let t = 0
        for (const k of Stats.KEYS) t += (o && o[k]) || 0
        return t
    }

    // quick fade when the page or the Pokémon changes
    onPageChanged: fade.restart()
    onIndexChanged: fade.restart()
    onListChanged: fade.restart()
    NumberAnimation { id: fade; target: body; property: "opacity"; from: 0; to: 1; duration: 120; easing.type: Easing.OutQuad }

    Rectangle {
        anchors.fill: parent
        radius: 18
        color: sum.c.surface_container_low || "#191c20"
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true }   // nothing reaches the face below
    }

    // ---- header: page tabs, hint ----
    Item {
        id: header
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
        height: 28
        Row {
            spacing: 6
            anchors.verticalCenter: parent.verticalCenter
            Repeater {
                model: ["Info", "Stats", "Moves · soon"]
                Rectangle {
                    required property string modelData
                    required property int index
                    readonly property bool on: index === sum.page
                    readonly property bool soon: index >= sum.pages
                    width: tabLabel.implicitWidth + 20
                    height: 26
                    radius: 13
                    color: on ? Qt.alpha(sum.c.primary || "#aec9eb", 0.22)
                         : tabMouse.containsMouse && !soon ? Qt.alpha(sum.c.surface_container_high || "#272a2f", 0.9) : "transparent"
                    Text {
                        id: tabLabel
                        anchors.centerIn: parent
                        text: modelData
                        font.family: sum.font
                        font.pixelSize: 13
                        font.weight: on ? Font.DemiBold : Font.Normal
                        color: on ? (sum.c.primary || "#aec9eb") : (sum.c.on_surface_variant || "#c3c7cf")
                        opacity: soon ? 0.45 : 1
                    }
                    MouseArea {
                        id: tabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !parent.soon
                        onClicked: sum.page = parent.index
                    }
                }
            }
        }
        Text {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: "←/→ next · Tab page · Esc back"
            font.family: sum.font
            font.pixelSize: 11
            color: sum.c.on_surface_variant || "#c3c7cf"
            opacity: 0.7
        }
    }

    Item {
        id: body
        anchors { left: parent.left; right: parent.right; top: header.bottom; bottom: parent.bottom
                  leftMargin: 20; rightMargin: 20; topMargin: 12; bottomMargin: 16 }

        Text {
            anchors.centerIn: parent
            visible: !sum.member
            text: "No Pokémon here"
            font.family: sum.font
            font.pixelSize: 13
            color: sum.c.on_surface_variant || "#c3c7cf"
        }

        // ---- Info ----
        Item {
            anchors.fill: parent
            visible: !!sum.member && sum.page === 0
            Column {
                id: leftCol
                width: 180
                spacing: 6
                PokeSprite {
                    width: 160; height: 160
                    anchors.horizontalCenter: parent.horizontalCenter
                    cache: sum.cache
                    species: sum.species
                    shiny: !!(sum.member && sum.member.shiny)
                    playing: true
                    glyphColor: sum.c.on_surface_variant || "#888888"
                    glyphFont: sum.api ? sum.api.monoFont : glyphFont
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: sum.member ? (sum.member.shiny ? "✨ " : "") + Party.displayName(sum.member, sum.dex) : ""
                    font.family: sum.font
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                    color: sum.c.on_surface || "#e1e2e8"
                }
            }
            Column {
                anchors { left: leftCol.right; leftMargin: 20; right: parent.right; top: parent.top }
                spacing: 8
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: sum.headText()
                    font.family: sum.font
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    color: sum.c.on_surface || "#e1e2e8"
                }
                TypePills {
                    visible: !!sum.info
                    types: sum.info ? sum.info.types : []
                    font: sum.font
                    size: 12
                }
                Text {
                    text: sum.member ? "Lv " + sum.member.level : ""
                    font.family: sum.font
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    color: sum.c.on_surface || "#e1e2e8"
                }
                Column {
                    width: parent.width
                    spacing: 3
                    Rectangle {
                        width: Math.min(parent.width, 320)
                        height: 6
                        radius: 3
                        color: Qt.alpha(sum.c.on_surface_variant || "#c3c7cf", 0.2)
                        Rectangle {
                            width: parent.width * sum.xpFrac()
                            height: parent.height
                            radius: 3
                            color: sum.c.primary || "#aec9eb"
                        }
                    }
                    Text {
                        text: sum.xpText()
                        font.family: sum.font
                        font.pixelSize: 11
                        color: sum.c.on_surface_variant || "#c3c7cf"
                    }
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: sum.natureText()
                    font.family: sum.font
                    font.pixelSize: 13
                    color: sum.c.on_surface || "#e1e2e8"
                }
                Text {
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: sum.metText()
                    font.family: sum.font
                    font.pixelSize: 13
                    color: sum.c.on_surface || "#e1e2e8"
                }
                Text {
                    visible: !!(sum.member && sum.member.waiting)
                    text: "Ready to evolve"
                    font.family: sum.font
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: sum.c.tertiary || "#d6bee4"
                }
                Text {
                    width: parent.width
                    wrapMode: Text.Wrap
                    visible: !!sum.info
                    text: sum.info ? sum.lineText() : ""
                    font.family: sum.font
                    font.pixelSize: 11
                    color: sum.c.on_surface_variant || "#c3c7cf"
                }
            }
        }

        // ---- Stats ----
        Item {
            anchors.fill: parent
            visible: !!sum.member && sum.page === 1
            Text {
                anchors.centerIn: parent
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                visible: !sum.stats
                text: "Stats need a Pokédex update: click the red bar at the bottom of the party"
                font.family: sum.font
                font.pixelSize: 13
                color: sum.c.on_surface_variant || "#c3c7cf"
            }
            Column {
                visible: !!sum.stats
                width: parent.width
                spacing: 10
                Repeater {
                    model: Stats.KEYS
                    Item {
                        id: row
                        required property string modelData
                        required property int index
                        readonly property var effect: sum.member ? Stats.natureEffect(sum.member.nature) : ({ up: "", down: "" })
                        readonly property bool up: effect.up === modelData
                        readonly property bool down: effect.down === modelData
                        readonly property color tone: up ? (sum.c.primary || "#aec9eb") : down ? (sum.c.error || "#ffb4ab") : (sum.c.on_surface || "#e1e2e8")
                        readonly property int base: sum.info && sum.info.stats ? sum.info.stats[index] || 0 : 0
                        width: parent.width
                        height: 22
                        Text {
                            id: statName
                            width: 110
                            anchors.verticalCenter: parent.verticalCenter
                            text: Stats.NAMES[row.modelData] + (row.up ? " ▲" : row.down ? " ▼" : "")
                            font.family: sum.font
                            font.pixelSize: 13
                            color: row.tone
                        }
                        Text {
                            id: statValue
                            anchors { left: statName.right; verticalCenter: parent.verticalCenter }
                            width: 48
                            horizontalAlignment: Text.AlignRight
                            text: sum.stats ? sum.stats[row.modelData] : ""
                            font.family: sum.font
                            font.pixelSize: 14
                            font.weight: Font.Bold
                            color: row.tone
                        }
                        Rectangle {
                            id: barBack
                            anchors { left: statValue.right; leftMargin: 14; right: ivText.left; rightMargin: 14
                                      verticalCenter: parent.verticalCenter }
                            height: 8
                            radius: 4
                            color: Qt.alpha(sum.c.on_surface_variant || "#c3c7cf", 0.18)
                            Rectangle {
                                width: parent.width * Math.min(1, row.base / 255)
                                height: parent.height
                                radius: 4
                                color: row.up ? (sum.c.primary || "#aec9eb") : row.down ? (sum.c.error || "#ffb4ab")
                                     : (sum.c.secondary || sum.c.primary || "#bcc7db")
                                opacity: 0.85
                            }
                        }
                        Text {
                            id: ivText
                            anchors { right: evText.left; verticalCenter: parent.verticalCenter }
                            width: 56
                            text: "IV " + ((sum.member && sum.member.ivs && sum.member.ivs[row.modelData]) || 0)
                            font.family: sum.font
                            font.pixelSize: 12
                            color: sum.c.on_surface_variant || "#c3c7cf"
                        }
                        Text {
                            id: evText
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            width: 60
                            text: "EV " + ((sum.member && sum.member.evs && sum.member.evs[row.modelData]) || 0)
                            font.family: sum.font
                            font.pixelSize: 12
                            color: sum.c.on_surface_variant || "#c3c7cf"
                        }
                    }
                }
                Item { width: 1; height: 4 }
                Text {
                    text: sum.member ? "EVs " + Stats.evTotal(sum.member.evs) + " / " + Stats.EV_TOTAL
                                       + " · IVs total " + sum.total(sum.member.ivs) + " / " + (Stats.IV_MAX * 6) : ""
                    font.family: sum.font
                    font.pixelSize: 12
                    color: sum.c.on_surface_variant || "#c3c7cf"
                }
            }
        }
    }
}
