// The Log tab: what the team did on its walks (the save's journal), newest first, grouped by day.
// ↑/↓ and PageUp/PageDown move the cursor. A fight with a stored log (the fights file) has a ▶: Enter or a click
// opens it in the match view (`watch`). Opening the tab marks everything as seen ("While you were away" goes away).
import QtQuick

Item {
    id: log
    property var api: null
    property var pv: null
    signal watch(string id)
    readonly property var c: api ? api.colors : ({})
    readonly property string font: api ? api.font : ""
    readonly property var st: pv ? pv.state : null
    readonly property var rows: {
        if (!st) return []
        let prev = ""
        return st.journal.slice().reverse().map(e => {
            const day = Qt.formatDate(new Date(e.t), "dddd d MMMM")
            const r = { head: day !== prev ? day : "", time: pv.clock(e.t), text: pv.journalText(e),
                        type: e.type, fresh: e.t > seenAt, fight: e.fight && pv.fightById(e.fight) ? e.fight : "" }
            prev = day
            return r
        })
    }
    // what was new when the tab opened keeps its dot while it stays open
    property double seenAt: Infinity
    onVisibleChanged: if (visible && pv && st) { seenAt = st.seenUntil || 0; Qt.callLater(pv.markSeen) }

    function handleKey(k) {
        if (k === Qt.Key_Return || k === Qt.Key_Enter) {
            const r = rows[list.currentIndex]
            if (r && r.fight) watch(r.fight)
            return true
        }
        const step = k === Qt.Key_Up ? -1 : k === Qt.Key_Down ? 1 : k === Qt.Key_PageUp ? -10 : k === Qt.Key_PageDown ? 10 : 0
        if (!step) return false
        list.currentIndex = Math.max(0, Math.min(rows.length - 1, list.currentIndex + step))
        return true
    }

    ListView {
        id: list
        anchors.fill: parent
        clip: true
        model: log.rows
        highlightMoveDuration: 0
        boundsBehavior: Flickable.StopAtBounds
        delegate: Column {
          id: entry
          required property var modelData
          required property int index
          Text {
            visible: !!entry.modelData.head
            height: 30
            verticalAlignment: Text.AlignBottom
            bottomPadding: 4
            text: entry.modelData.head
            font.family: log.font
            font.pixelSize: 12
            font.weight: Font.DemiBold
            color: log.c.primary || "#aec9eb"
          }
          Rectangle {
            width: list.width
            height: 22
            radius: 6
            color: entry.index === list.currentIndex ? Qt.alpha(log.c.primary || "#aec9eb", 0.14) : "transparent"
            Row {
              spacing: 12
              height: parent.height
              Text {
                  width: 44
                  text: entry.modelData.time
                  font.family: log.api ? log.api.monoFont : ""
                  font.pixelSize: 11
                  color: log.c.on_surface_variant || "#c3c6cf"
                  anchors.verticalCenter: parent.verticalCenter
              }
              Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: (entry.modelData.fight ? "▶ " : "") + entry.modelData.text
                  font.family: log.font
                  font.pixelSize: 13
                  font.weight: entry.modelData.type === "caught" || entry.modelData.type === "badge" || entry.modelData.type === "hatched" ? Font.DemiBold : Font.Normal
                  color: entry.modelData.type === "encounter" || entry.modelData.type === "noThrow" ? (log.c.on_surface_variant || "#c3c6cf") : (log.c.on_surface || "#e2e2e9")
              }
              Rectangle {
                  anchors.verticalCenter: parent.verticalCenter
                  visible: entry.modelData.fresh
                  width: 6; height: 6; radius: 3
                  color: log.c.tertiary || "#d8bde3"
              }
            }
            MouseArea {
              anchors.fill: parent
              cursorShape: entry.modelData.fight ? Qt.PointingHandCursor : Qt.ArrowCursor
              onClicked: { list.currentIndex = entry.index; if (entry.modelData.fight) log.watch(entry.modelData.fight) }
            }
          }
        }
    }
    Text {
        anchors.centerIn: parent
        visible: !log.rows.length
        text: "Nothing yet. The team walks its route while the desktop runs."
        font.family: log.font
        font.pixelSize: 13
        color: log.c.on_surface_variant || "#c3c6cf"
    }
}
