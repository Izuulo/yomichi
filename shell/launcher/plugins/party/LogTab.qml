// The Log tab: what the team did on its walks (the save's journal), newest first, grouped by day.
// ↑/↓ and PageUp/PageDown scroll. Opening it marks everything as seen ("While you were away" goes away).
import QtQuick

Item {
    id: log
    property var api: null
    property var pv: null
    readonly property var c: api ? api.colors : ({})
    readonly property string font: api ? api.font : ""
    readonly property var st: pv ? pv.state : null
    readonly property var rows: {
        if (!st) return []
        let prev = ""
        return st.journal.slice().reverse().map(e => {
            const day = Qt.formatDate(new Date(e.t), "dddd d MMMM")
            const r = { head: day !== prev ? day : "", time: pv.clock(e.t), text: pv.journalText(e),
                        type: e.type, fresh: e.t > seenAt }
            prev = day
            return r
        })
    }
    // what was new when the tab opened keeps its dot while it stays open
    property double seenAt: Infinity
    onVisibleChanged: if (visible && pv && st) { seenAt = st.seenUntil || 0; Qt.callLater(pv.markSeen) }

    function handleKey(k) {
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
          required property var modelData
          Text {
            visible: !!modelData.head
            height: 30
            verticalAlignment: Text.AlignBottom
            bottomPadding: 4
            text: modelData.head
            font.family: log.font
            font.pixelSize: 12
            font.weight: Font.DemiBold
            color: log.c.primary || "#aec9eb"
          }
          Row {
            spacing: 12
            height: 22
            Text {
                width: 44
                text: modelData.time
                font.family: log.api ? log.api.monoFont : ""
                font.pixelSize: 11
                color: log.c.on_surface_variant || "#c3c6cf"
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: modelData.text
                font.family: log.font
                font.pixelSize: 13
                font.weight: modelData.type === "caught" || modelData.type === "badge" || modelData.type === "hatched" ? Font.DemiBold : Font.Normal
                color: modelData.type === "encounter" || modelData.type === "noThrow" ? (log.c.on_surface_variant || "#c3c6cf") : (log.c.on_surface || "#e2e2e9")
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                visible: modelData.fresh
                width: 6; height: 6; radius: 3
                color: log.c.tertiary || "#d8bde3"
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
