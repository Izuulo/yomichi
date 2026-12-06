// Desktops dropdown (right click the desktops pill): each desktop of this monitor with its windows' icons
// (click a desktop to go there, an icon to focus that window), x removes a desktop (its windows move left),
// + adds one, the Linked switch is Super+K, and Mission Control opens the overview.
import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Hyprland
import qs.services
import qs.core

Item {
    id: root
    property string screenName: ""
    property string arg: ""
    readonly property var c: Config.colors
    readonly property int off: Hypr.offset(screenName)
    readonly property var mon: Hyprland.monitors.values.find(m => m.name === screenName) || null
    readonly property int activeId: mon && mon.activeWorkspace ? mon.activeWorkspace.id : -1
    implicitWidth: 380
    implicitHeight: col.implicitHeight
    Component.onCompleted: Hyprland.refreshToplevels()

    function windowsOn(id) {
        void Hyprland.toplevels.values.length
        return Hyprland.toplevels.values.filter(t => t.workspace && t.workspace.id === id)
    }
    function iconOf(t) {
        const cls = t.lastIpcObject ? (t.lastIpcObject.class || t.lastIpcObject.initialClass || "") : ""
        const e = cls ? DesktopEntries.heuristicLookup(cls) : null
        // "" when the theme has no icon for it; the row then shows a plain window glyph
        return Quickshell.iconPath(e && e.icon ? e.icon : cls.toLowerCase(), true)
    }

    Column {
        id: col
        width: parent.width
        spacing: 4
        Header {
            width: parent.width
            title: "Desktops"
            subtitle: Hypr.unlinked ? "Monitors switch on their own" : "Both monitors switch together"
            Label { text: "Linked"; size: 11; color: root.c.on_surface_variant; anchors.verticalCenter: parent.verticalCenter }
            Toggle { checked: !Hypr.unlinked; onToggled: Hypr.toggleLink() }
        }
        Repeater {
            model: Hypr.spaces
            ListRow {
                id: d
                required property int index
                readonly property int wsId: root.off + index + 1
                readonly property var wins: root.windowsOn(wsId)
                width: col.width
                implicitHeight: 44
                glyph: 0
                title: ""
                active: root.activeId === wsId
                onClicked: Hypr.focusWorkspace(wsId)
                Label {
                    parent: d
                    x: 14; anchors.verticalCenter: parent.verticalCenter
                    text: d.index + 1; size: 15; font.weight: Font.Bold
                    color: d.active ? root.c.primary : root.c.on_surface
                }
                Row {
                    parent: d
                    x: 42; anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Label { visible: d.wins.length === 0; text: "Empty"; size: 11; font.weight: Font.Normal; color: root.c.on_surface_variant; anchors.verticalCenter: parent.verticalCenter }
                    Repeater {
                        model: d.wins.slice(0, 9)
                        Item {
                            required property var modelData
                            readonly property string src: root.iconOf(modelData)
                            width: 22; height: 22
                            IconImage { anchors.fill: parent; visible: !!parent.src; source: parent.src }
                            Label { anchors.centerIn: parent; visible: !parent.src; text: String.fromCodePoint(0xF05B6); size: 16; color: Config.colors.on_surface_variant }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: Hypr.dispatch('hl.dsp.focus({ window = "address:0x' + modelData.address.replace(/^0x/, '') + '" })')
                            }
                        }
                    }
                    Label { visible: d.wins.length > 9; text: "+" + (d.wins.length - 9); size: 11; color: root.c.on_surface_variant; anchors.verticalCenter: parent.verticalCenter }
                }
                Btn { visible: Hypr.spaces > 1 && (d.hovered || xh.hovered); glyph: 0xF0156; implicitHeight: 26; implicitWidth: 26
                      HoverHandler { id: xh }
                      onClicked: Hypr.removeDesktop(d.index + 1) }
            }
        }
        Row {
            spacing: 8
            topPadding: 4
            Btn { visible: Hypr.spaces < Hypr.link; glyph: 0xF0415; text: "New desktop"; onClicked: Hypr.addDesktop() }
            Btn { glyph: 0xF0573; text: "Mission Control"; onClicked: { Ui.close(); Hypr.missionControl() } }
        }
    }
}
