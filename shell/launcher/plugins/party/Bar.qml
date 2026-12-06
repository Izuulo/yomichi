// The `:` bar (plugin.json "bar": true, loaded by BarHost): the walking scene left of the field, the game menu right.
import QtQuick

Item {
    id: bar
    property var api
    readonly property int leftW: 268
    readonly property int rightW: 268
    readonly property int wantH: 76
    readonly property var pv: api ? api.provider("party") : null
    readonly property var st: pv && pv.status === "ok" ? pv.state : null
    readonly property var leader: st && st.team && st.team.length ? st.team[0] : null
    // the day's pace: 1x, up to 2x at 10 contributions today (the spec's idle pace)
    readonly property real pace: {
        if (!pv || !st) return 1
        let c = (pv.days || {})[pv.today()] || 0
        if (pv.today() === st.start) c = Math.max(0, c - (st.baseline || 0))
        return 1 + Math.min(1, c / 10)
    }

    Scene {
        x: 10; y: 7
        width: bar.leftW - 14; height: bar.height - 14
        route: bar.st && bar.st.route ? bar.st.route : "meadow"
        pace: bar.pace
        cache: bar.pv ? bar.pv.cache : ""
        leader: bar.leader ? bar.leader.species : 0
        shiny: bar.leader ? !!bar.leader.shiny : false
        edge: bar.api ? Qt.alpha(bar.api.colors.on_surface, 0.15) : "#30ffffff"
        event: bar.pv ? bar.pv.lastEvent : null
        battle: bar.pv ? bar.pv.lastBattle : null
        resting: bar.pv ? bar.pv.resting : false
    }

    // the test save is active
    Text {
        x: 14; y: 9
        visible: !!bar.pv && bar.pv.isTest
        text: "TEST"
        font.family: bar.api ? bar.api.font : ""
        font.pixelSize: 10
        font.weight: Font.DemiBold
        color: bar.api ? bar.api.colors.tertiary : "#d8bde3"
    }

    Menu {
        id: menu
        api: bar.api
        st: bar.st
        x: bar.width - bar.rightW + 4; y: 0
        width: bar.rightW - 14; height: bar.height
    }

    // Ctrl+1…5 open the menu's tabs.
    function barKey(e) {
        if (!(e.modifiers & Qt.ControlModifier)) return false
        const i = e.key - Qt.Key_1
        if (i < 0 || i > 4) return false
        return menu.openTab(i)
    }
}
