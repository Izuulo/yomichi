// Preview of a party row: the sprite, number and name, types, genus, Pokédex text and the evolution line,
// then the member's level and nature or where the species stands (can join, in your box, can buy for ₽ …, not seen yet).
import QtQuick
import "dex.js" as Dex
import "party.js" as Party

Item {
    id: pv
    property var entry: null
    property var api: null
    readonly property var c: api ? api.colors : ({})
    readonly property var party: api ? api.provider("party") : null
    readonly property var dex: party ? party.dex : ({})
    readonly property var member: party && entry && entry.uid ? party.memberByUid(entry.uid) : null
    readonly property var place: member ? Party.find(party.state, member.uid) : null
    readonly property int boxNo: place && place.where === "box" ? place.box + 1 : 0   // 1-based, 0 on the team
    readonly property int species: member ? member.species : entry && entry.species ? entry.species : 0
    readonly property var info: species && dex[species] ? dex[species] : null
    readonly property string font: api ? api.font : ""
    property string joinHint: "Ctrl+Enter gets it"   // the face says "Enter"

    function lineText() {
        const stages = Dex.line(dex, species)
        if (stages.length < 2) return "Doesn't evolve"
        // "Pichu → Pikachu Lv 20 (friendship) → Raichu Lv 30 (Thunder Stone)"; a stage of many branches lists names only.
        return stages.map((st, i) => !i ? Dex.name(dex, st[0].id)
                          : st.length > 3 ? st.map(s => Dex.name(dex, s.id)).join(", ")
                          : st.map(s => Dex.name(dex, s.id) + " " + Dex.howText(s)).join(" / ")).join("  →  ")
    }
    function statusText() {
        if (!party) return ""
        if (!party.hasDex) return party.fetching ? party.fetchLine : "The Pokédex isn't downloaded yet: Enter opens the party to get it"
        if (member) {
            const need = Party.levelCost(member.level)
            return "Lv " + member.level + (member.level < 100 ? " · " + member.xp + " / " + need + " XP" : "") + " · " + member.nature
                   + (boxNo ? " · Box " + boxNo : "") + (member.waiting ? " · ready to evolve" : "")
        }
        if (!species) return party.state ? "" : "Enter: choose your first Pokémon. GitHub contributions give it XP."
        const w = party.where(species)
        return w ? w.charAt(0).toUpperCase() + w.slice(1) + (w === "can join" || w.indexOf("can buy") === 0 ? " · " + joinHint : "") : ""
    }

    // Spotlight's window keeps its height, so the pane has ~200 px: sprite beside the name, then a few short lines.
    Column {
        anchors.fill: parent
        spacing: 8
        Row {
            width: parent.width
            spacing: 12
            PokeSprite {
                id: sprite
                width: 84; height: 84
                cache: pv.party ? pv.party.cache : ""
                species: pv.species
                shiny: !!(pv.member && pv.member.shiny)
                glyphColor: pv.c.on_surface_variant || "#888888"
                glyphFont: pv.api ? pv.api.monoFont : glyphFont
            }
            Column {
                width: parent.width - sprite.width - 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: !pv.species ? (pv.entry ? pv.entry.title : "")
                          : (pv.member && pv.member.shiny ? "✨ " : "") + (pv.member ? pv.party.name(pv.member) : Dex.name(pv.dex, pv.species))
                    font.family: pv.font
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                    color: pv.c.on_surface
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    visible: pv.species > 0
                    text: Dex.number(pv.species) + (pv.info ? " · " + pv.info.genus : "")
                          + (pv.member && pv.member.nickname ? " · " + Dex.name(pv.dex, pv.species) : "")
                    font.family: pv.font
                    font.pixelSize: 12
                    color: pv.c.on_surface_variant
                }
                TypePills {
                    visible: !!pv.info
                    types: pv.info ? pv.info.types : []
                    font: pv.font
                }
            }
        }
        Text {
            width: parent.width
            wrapMode: Text.Wrap
            visible: text !== ""
            text: pv.statusText()
            font.family: pv.font
            font.pixelSize: 12
            font.weight: Font.DemiBold
            color: pv.c.primary || pv.c.on_surface
        }
        Text {
            width: parent.width
            wrapMode: Text.Wrap
            visible: !!pv.info
            text: pv.info ? pv.lineText() : ""
            font.family: pv.font
            font.pixelSize: 11
            color: pv.c.on_surface_variant
        }
        Text {
            width: parent.width
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            visible: !!pv.info && text !== ""
            text: pv.info ? pv.info.text : ""
            font.family: pv.font
            font.pixelSize: 12
            color: pv.c.on_surface
            opacity: 0.75
        }
    }
}
