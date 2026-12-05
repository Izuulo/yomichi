// Clock dropdown: today's date and a month calendar (weeks start Monday, ISO week numbers). ‹ › change month,
// clicking the title or "Today" jumps back. Scroll over the grid changes month too.
import QtQuick
import Quickshell
import qs.services
import qs.core

Item {
    id: root
    property string screenName: ""
    property string arg: ""
    readonly property var c: Config.colors
    implicitWidth: 320
    implicitHeight: col.implicitHeight

    SystemClock { id: clock; precision: SystemClock.Seconds }
    property int year: clock.date.getFullYear()
    property int month: clock.date.getMonth()
    Component.onCompleted: { year = clock.date.getFullYear(); month = clock.date.getMonth() }
    function shift(d) { let m = month + d, y = year; while (m < 0) { m += 12; y-- } while (m > 11) { m -= 12; y++ } month = m; year = y }
    function today() { year = clock.date.getFullYear(); month = clock.date.getMonth() }
    // 6 rows x 7 days starting at the Monday on/before the 1st
    readonly property var days: {
        const first = new Date(year, month, 1)
        const start = new Date(year, month, 1 - ((first.getDay() + 6) % 7))
        const out = []
        for (let i = 0; i < 42; i++) out.push(new Date(start.getFullYear(), start.getMonth(), start.getDate() + i))
        return out
    }
    function isoWeek(d) {
        const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()))
        const day = t.getUTCDay() || 7
        t.setUTCDate(t.getUTCDate() + 4 - day)
        const y0 = new Date(Date.UTC(t.getUTCFullYear(), 0, 1))
        return Math.ceil(((t - y0) / 86400000 + 1) / 7)
    }

    Column {
        id: col
        width: parent.width
        spacing: 10
        Column {
            x: 4
            spacing: 0
            Label { text: Qt.formatDateTime(clock.date, "HH:mm:ss"); size: 30; font.weight: Font.Bold }
            Label { text: Qt.formatDateTime(clock.date, "dddd d MMMM yyyy"); size: 12; font.weight: Font.Normal; color: root.c.on_surface_variant }
        }
        Rectangle { width: parent.width; height: 1; color: Qt.alpha(root.c.outline, 0.25) }
        Item {
            width: parent.width; height: 30
            Label {
                x: 4; anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDate(new Date(root.year, root.month, 1), "MMMM yyyy")
                size: 14; font.weight: Font.Bold
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.today() }
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 6
                Btn { glyph: 0xF0141; onClicked: root.shift(-1) }
                Btn { text: "Today"; onClicked: root.today() }
                Btn { glyph: 0xF0142; onClicked: root.shift(1) }
            }
        }
        Grid {
            id: grid
            columns: 8
            columnSpacing: 0
            rowSpacing: 2
            readonly property real cell: (col.width) / 8
            Repeater {
                model: ["", "Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                Label { required property string modelData; width: grid.cell; height: 22; horizontalAlignment: Text.AlignHCenter; text: modelData; size: 10; color: root.c.on_surface_variant }
            }
            Repeater {
                model: 48
                Item {
                    id: cellItem
                    required property int index
                    readonly property bool weekCol: index % 8 === 0
                    readonly property var d: root.days[Math.floor(index / 8) * 7 + (index % 8) - 1] || null
                    readonly property bool isToday: !!d && !weekCol && d.toDateString() === clock.date.toDateString()
                    readonly property bool inMonth: !!d && d.getMonth() === root.month
                    width: grid.cell; height: 32
                    Rectangle {
                        anchors.centerIn: parent
                        width: 30; height: 30; radius: 15
                        visible: cellItem.isToday
                        color: root.c.primary
                    }
                    Label {
                        anchors.centerIn: parent
                        text: cellItem.weekCol ? (root.days[Math.floor(cellItem.index / 8) * 7] ? root.isoWeek(root.days[Math.floor(cellItem.index / 8) * 7]) : "") : (cellItem.d ? cellItem.d.getDate() : "")
                        size: cellItem.weekCol ? 9 : 12
                        font.weight: cellItem.isToday ? Font.Bold : Font.Normal
                        color: cellItem.isToday ? root.c.on_primary : cellItem.weekCol ? Qt.alpha(root.c.on_surface_variant, 0.6)
                             : cellItem.inMonth ? root.c.on_surface : Qt.alpha(root.c.on_surface_variant, 0.4)
                    }
                }
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: ev => root.shift(ev.angleDelta.y > 0 ? -1 : 1)
    }
}
