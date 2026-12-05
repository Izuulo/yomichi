// Shortcuts: the list of keywords, and the form that adds or edits one.
// List: ↑ ↓ move, Enter edits (on "+ Add" adds), n adds, Delete asks and Delete/Enter again removes.
// Form: ↑ ↓ / Tab between fields, ← → change the type, Enter saves, Esc goes back to the list.
// For an App, Tab in the Target field fills in the best matching app's id.
import QtQuick
import Quickshell
import "../../lib/settings.js" as Settings
import "../../lib/match.js" as Match

FocusScope {
    id: tab
    property var face: null
    readonly property var c: face ? face.c : ({})
    readonly property string font: face ? face.font : ""
    readonly property var list: face && face.settings ? face.settings.shortcuts : []
    readonly property var types: ["url", "app", "command"]
    property int current: 0          // list row; list.length is the "+ Add" row
    property int confirming: -1      // row waiting for a second Delete / Enter to be removed
    property int editing: -2         // -2: the list; -1: a new shortcut; >= 0: the one being edited
    property int typeIdx: 0
    property int field: 0
    property bool tried: false       // show the form's errors only after a first Save attempt
    readonly property bool formOpen: editing > -2
    readonly property int fieldCount: typeIdx === 0 ? 5 : 4

    function draft() {
        return { keyword: kw.text.trim().toLowerCase(), name: nm.text.trim(), type: types[typeIdx],
                 target: tg.text.trim(), search: typeIdx === 0 ? se.text.trim() : "" }
    }
    readonly property var errors: formOpen ? Settings.validateShortcut(draft(), list.filter((_, j) => j !== editing)).errors : []
    readonly property var appSuggest: {
        if (!formOpen || typeIdx !== 1 || !tg.text.trim()) return []
        const q = tg.text.trim(), out = []
        for (const e of DesktopEntries.applications.values) {
            if (e.noDisplay) continue
            const s = Match.best(q, [e.name, e.id])
            if (s >= 0.5) out.push({ id: e.id, name: e.name, s: s })
        }
        return out.sort((a, b) => b.s - a.s).slice(0, 3)
    }

    function openEditor(i) {
        const s = i >= 0 ? list[i] : { keyword: "", name: "", type: "url", target: "", search: "" }
        editing = i
        confirming = -1
        tried = false
        kw.text = s.keyword
        nm.text = s.name
        typeIdx = Math.max(0, types.indexOf(s.type))
        tg.text = s.target
        se.text = s.search || ""
        focusField(0)
    }
    function closeEditor() { editing = -2; tab.forceActiveFocus() }
    function save() {
        tried = true
        if (errors.length) return
        const d = draft()
        if (!d.search) delete d.search
        if (!d.name) d.name = d.keyword
        const next = list.slice()
        if (editing >= 0) next[editing] = d; else next.push(d)
        const at = editing >= 0 ? editing : next.length - 1
        face.set("shortcuts", next)
        current = at
        closeEditor()
    }
    function remove(i) {
        face.set("shortcuts", list.filter((_, j) => j !== i))
        confirming = -1
        current = Math.min(current, list.length)
    }
    function focusField(i) {
        field = (i + fieldCount) % fieldCount
        if (field === 2) typeRow.forceActiveFocus()
        else [kw, nm, null, tg, se][field].focusIn()
    }
    function tabFromTarget() {
        if (typeIdx === 1 && appSuggest.length && tg.text !== appSuggest[0].id) { tg.text = appSuggest[0].id; tg.focusIn() }
        else focusField(field + 1)
    }

    Keys.onPressed: event => {
        if (formOpen) return
        const k = event.key, n = list.length + 1
        const enter = k === Qt.Key_Return || k === Qt.Key_Enter
        const del = k === Qt.Key_Delete || k === Qt.Key_Backspace
        if (k === Qt.Key_Down || (k === Qt.Key_Tab && !event.modifiers)) { current = (current + 1) % n; confirming = -1 }
        else if (k === Qt.Key_Up) { current = (current + n - 1) % n; confirming = -1 }
        else if (enter) { if (confirming === current) remove(current); else openEditor(current < list.length ? current : -1) }
        else if (del && current < list.length) { if (confirming === current) remove(current); else confirming = current }
        else if (k === Qt.Key_N && !event.modifiers) openEditor(-1)
        else if (k === Qt.Key_Escape && confirming >= 0) confirming = -1
        else return
        event.accepted = true
    }

    // ---- the list ----
    ListView {
        id: lv
        visible: !tab.formOpen
        anchors.fill: parent
        spacing: 6
        clip: true
        model: tab.list.length + 1
        currentIndex: tab.current
        highlightMoveDuration: 0
        delegate: SettingRow {
            id: r
            required property int index
            readonly property bool add: index === tab.list.length
            readonly property var sc: add ? null : tab.list[index]
            width: lv.width; c: tab.c; font: tab.font
            on: index === tab.current
            label: add ? "+   Add a shortcut" : sc.keyword.padEnd(Math.max(8, sc.keyword.length + 2)) + sc.name
            note: add ? (tab.list.length ? "Enter or n" : "e.g.  gh → https://github.com,  or  ff → an app")
                : tab.confirming === index ? "Press Delete or Enter again to remove it"
                : sc.type + "   ·   " + sc.target + (sc.search ? "   ·   search: " + sc.search : "")
            noteColor: tab.confirming === index ? tab.c.error : null
            onClicked: {
                if (tab.current !== index) { tab.current = index; tab.confirming = -1 }
                else tab.openEditor(add ? -1 : index)
            }
            Text {
                visible: !r.add && r.on
                text: tab.confirming === r.index ? "Remove" : "Delete"
                color: tab.confirming === r.index ? tab.c.error : tab.c.on_surface_variant
                font.family: tab.font
                font.pixelSize: 12
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    onClicked: { if (tab.confirming === r.index) tab.remove(r.index); else tab.confirming = r.index }
                }
            }
        }
    }

    // ---- the form ----
    Column {
        id: form
        visible: tab.formOpen
        width: parent.width
        spacing: 7
        Text {
            text: tab.editing >= 0 ? "Edit shortcut" : "New shortcut"
            color: tab.c.on_surface
            font.family: tab.font
            font.pixelSize: 15
            font.bold: true
            bottomPadding: 2
        }
        Field {
            id: kw
            width: parent.width; c: tab.c; font: tab.font
            label: "Keyword"; placeholder: "gh   (what you type)"
            onFocused: tab.field = 0
            onNavigate: d => tab.focusField(tab.field + d)
            onTabbed: tab.focusField(tab.field + 1)
            onSubmit: tab.save()
            onCancel: tab.closeEditor()
        }
        Field {
            id: nm
            width: parent.width; c: tab.c; font: tab.font
            label: "Name"; placeholder: "GitHub   (shown as “Open GitHub”)"
            onFocused: tab.field = 1
            onNavigate: d => tab.focusField(tab.field + d)
            onTabbed: tab.focusField(tab.field + 1)
            onSubmit: tab.save()
            onCancel: tab.closeEditor()
        }
        FocusScope {
            id: typeRow
            width: parent.width
            height: 40
            Rectangle {
                anchors.fill: parent
                radius: 10
                color: Qt.alpha(tab.c.surface_container_high, typeRow.activeFocus ? 0.95 : 0.5)
                border.width: 1
                border.color: typeRow.activeFocus ? tab.c.primary : Qt.alpha(tab.c.outline, 0.3)
            }
            MouseArea { anchors.fill: parent; onClicked: tab.focusField(2) }
            Text {
                x: 12; width: 100
                anchors.verticalCenter: parent.verticalCenter
                text: "Type"
                color: tab.c.on_surface_variant
                font.family: tab.font
                font.pixelSize: 13
            }
            Choice {
                x: 112
                anchors.verticalCenter: parent.verticalCenter
                c: tab.c; font: tab.font
                options: ["URL", "App", "Command"]
                index: tab.typeIdx
                onPicked: i => { tab.typeIdx = i; tab.focusField(2) }
            }
            Keys.onPressed: event => {
                if (event.modifiers & Qt.ControlModifier) return
                const k = event.key
                if (k === Qt.Key_Left) tab.typeIdx = (tab.typeIdx + 2) % 3
                else if (k === Qt.Key_Right || k === Qt.Key_Space) tab.typeIdx = (tab.typeIdx + 1) % 3
                else if (k === Qt.Key_Down || k === Qt.Key_Tab) tab.focusField(3)
                else if (k === Qt.Key_Up || k === Qt.Key_Backtab) tab.focusField(1)
                else if (k === Qt.Key_Return || k === Qt.Key_Enter) tab.save()
                else if (k === Qt.Key_Escape) tab.closeEditor()
                else return
                event.accepted = true
            }
        }
        Field {
            id: tg
            width: parent.width; c: tab.c; font: tab.font
            label: ["URL", "App", "Command"][tab.typeIdx]
            placeholder: ["https://github.com", "firefox   (Tab picks the best match)", "kitty -e btop   ({query} = typed text)"][tab.typeIdx]
            onFocused: tab.field = 3
            onNavigate: d => tab.focusField(tab.field + d)
            onTabbed: tab.tabFromTarget()
            onSubmit: tab.save()
            onCancel: tab.closeEditor()
        }
        Row {
            visible: tab.appSuggest.length > 0
            x: 112
            spacing: 6
            Repeater {
                model: tab.appSuggest
                Rectangle {
                    required property var modelData
                    width: chip.implicitWidth + 18
                    height: 24
                    radius: 12
                    color: Qt.alpha(tab.c.surface_container_high, 0.9)
                    Text {
                        id: chip
                        anchors.centerIn: parent
                        text: modelData.name + "  (" + modelData.id + ")"
                        color: tab.c.on_surface
                        font.family: tab.font
                        font.pixelSize: 11
                    }
                    MouseArea { anchors.fill: parent; onClicked: { tg.text = modelData.id; tg.focusIn() } }
                }
            }
        }
        Field {
            id: se
            visible: tab.typeIdx === 0
            width: parent.width; c: tab.c; font: tab.font
            label: "Search URL"; placeholder: "https://github.com/search?q={query}   (optional)"
            onFocused: tab.field = 4
            onNavigate: d => tab.focusField(tab.field + d)
            onTabbed: tab.focusField(tab.field + 1)
            onSubmit: tab.save()
            onCancel: tab.closeEditor()
        }
        Text {
            width: parent.width
            visible: tab.tried && tab.errors.length > 0
            text: tab.errors.join("   ·   ")
            wrapMode: Text.WordWrap
            color: tab.c.error
            font.family: tab.font
            font.pixelSize: 12
        }
        Text {
            width: parent.width
            visible: !(tab.tried && tab.errors.length > 0)
            text: tab.typeIdx === 0 ? "With a Search URL, “" + (kw.text.trim() || "gh") + " tokio” searches for tokio."
                : tab.typeIdx === 2 ? "A {query} in the command takes what you type after the keyword."
                : "Launches the app by its desktop id."
            color: Qt.alpha(tab.c.on_surface_variant, 0.8)
            font.family: tab.font
            font.pixelSize: 11
        }
        Row {
            spacing: 8
            topPadding: 2
            Repeater {
                model: [{ t: "Save   ↵", save: true }, { t: "Cancel   Esc", save: false }]
                Rectangle {
                    required property var modelData
                    width: bt.implicitWidth + 26
                    height: 30
                    radius: 15
                    color: modelData.save ? Qt.alpha(tab.c.primary, tab.errors.length ? 0.4 : 0.95) : Qt.alpha(tab.c.surface_container_high, 0.9)
                    Text {
                        id: bt
                        anchors.centerIn: parent
                        text: modelData.t
                        color: modelData.save ? tab.c.on_primary : tab.c.on_surface
                        font.family: tab.font
                        font.pixelSize: 12
                    }
                    MouseArea { anchors.fill: parent; onClicked: modelData.save ? tab.save() : tab.closeEditor() }
                }
            }
        }
    }
}
