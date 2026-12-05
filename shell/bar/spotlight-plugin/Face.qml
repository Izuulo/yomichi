// Bar Settings face (menubar's Spotlight plugin; symlinked into spotlight/plugins/menubar).
// Edits ~/.config/menubar/settings.json directly; menubar watches the file and applies it live.
// Up/Down select a module, Space/Enter turns it on or off, Ctrl+Up/Down (or the arrows on the row) moves it.
// The list is the bar's order: left group, then right group (moving past the divider changes side), then the modules that are off.
import QtQuick
import Quickshell
import Quickshell.Io
import "settings.js" as S
import "modules.js" as M

FocusScope {
    id: face
    property var api: null
    readonly property var c: api ? api.colors : ({})
    readonly property string font: api ? api.font : ""
    readonly property string mono: api ? api.monoFont : "JetBrainsMono Nerd Font"
    readonly property string path: (api ? api.home : Quickshell.env("HOME")) + "/.config/menubar/settings.json"
    implicitWidth: 680
    implicitHeight: 560

    property var st: S.defaults()
    // one list for the view: {kind: "mod"|"divider"|"offhead", id}
    readonly property var rows: {
        const r = []
        st.left.forEach(id => r.push({ kind: "mod", id: id, on: true, side: "left" }))
        r.push({ kind: "divider" })
        st.right.forEach(id => r.push({ kind: "mod", id: id, on: true, side: "right" }))
        const off = S.hidden(st)
        if (off.length) r.push({ kind: "offhead" })
        off.forEach(id => r.push({ kind: "mod", id: id, on: false }))
        return r
    }
    property string current: st.left[0] || st.right[0] || ""

    FileView {
        id: fv
        path: face.path
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { face.st = S.normalize(JSON.parse(text())) } catch (e) { face.st = S.defaults() } }
        onLoadFailed: face.st = S.defaults()
    }
    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", face.path.replace(/\/[^/]*$/, "")])
    function save(n) { st = S.normalize(n); fv.setText(JSON.stringify(st, null, 2) + "\n") }
    function set(key, v) { const n = JSON.parse(JSON.stringify(st)); n[key] = v; save(n) }

    function step(d) {
        const mods = rows.filter(r => r.kind === "mod").map(r => r.id)
        const i = mods.indexOf(current)
        current = mods[Math.max(0, Math.min(mods.length - 1, (i < 0 ? 0 : i + d)))]
    }
    focus: true
    Keys.onPressed: ev => {
        const ctrl = ev.modifiers & Qt.ControlModifier
        if (ev.key === Qt.Key_Down) { if (ctrl) save(S.move(st, current, 1)); else step(1) }
        else if (ev.key === Qt.Key_Up) { if (ctrl) save(S.move(st, current, -1)); else step(-1) }
        else if (ev.key === Qt.Key_Space || ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) save(S.toggle(st, current))
        else return
        ev.accepted = true
    }

    component Glyph: Text {
        property int cp: 0
        text: cp ? String.fromCodePoint(cp) : ""
        font.family: face.mono
        font.pixelSize: 15
        color: face.c.on_surface || "white"
    }
    component Switch: Rectangle {
        id: sw
        property bool checked: false
        signal toggled()
        width: 40; height: 22; radius: 11
        color: checked ? (face.c.primary || "white") : Qt.alpha(face.c.outline || "#888", swm.containsMouse ? 0.6 : 0.4)
        Behavior on color { ColorAnimation { duration: 140 } }
        Rectangle {
            y: 3; x: sw.checked ? sw.width - width - 3 : 3
            width: 16; height: 16; radius: 8
            color: sw.checked ? (face.c.on_primary || "black") : (face.c.on_surface || "white")
            Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2 } }
        }
        MouseArea { id: swm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sw.toggled() }
    }
    component Arrow: Rectangle {
        id: ar
        property int cp: 0
        signal clicked()
        width: 26; height: 26; radius: 8
        color: am.containsMouse ? Qt.alpha(face.c.surface_container_highest || "#444", 0.9) : "transparent"
        Glyph { anchors.centerIn: parent; cp: ar.cp; font.pixelSize: 14; color: face.c.on_surface_variant || "grey" }
        MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ar.clicked() }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        // the bar as it'll look: one chip per module, left group | right group
        Rectangle {
            width: parent.width; height: 40; radius: 12
            color: Qt.alpha(face.c.surface_container || "#222", 0.8)
            Row {
                anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                spacing: 4
                Repeater { model: face.st.left; delegate: chip }
            }
            Row {
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                spacing: 4
                Repeater { model: face.st.right; delegate: chip }
            }
            Component {
                id: chip
                Rectangle {
                    required property string modelData
                    width: 28; height: 26; radius: 8
                    color: modelData === face.current ? Qt.alpha(face.c.primary || "#888", 0.3) : Qt.alpha(face.c.surface || "#111", 0.7)
                    border.width: 1
                    border.color: Qt.alpha(face.c.primary || "#888", modelData === face.current ? 0.8 : 0.3)
                    Glyph { anchors.centerIn: parent; cp: M.byId(modelData).glyph; font.pixelSize: 13 }
                    MouseArea { anchors.fill: parent; onClicked: face.current = parent.modelData }
                }
            }
        }

        Flickable {
            id: fl
            width: parent.width
            height: parent.height - 40 - extras.height - 20
            contentHeight: list.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: list
                width: fl.width
                Repeater {
                    model: face.rows
                    Loader {
                        required property var modelData
                        width: list.width
                        sourceComponent: modelData.kind === "mod" ? modRow : heading
                        onLoaded: item.entry = modelData
                    }
                }
            }
        }

        Column {
            id: extras
            width: parent.width
            spacing: 2
            Rectangle { width: parent.width; height: 1; color: Qt.alpha(face.c.outline || "#888", 0.25) }
            Item {
                width: parent.width; height: 40
                Column {
                    x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Text { text: "Bar on the LG too"; color: face.c.on_surface || "white"; font.family: face.font; font.pixelSize: 14 }
                    Text { text: face.st.lgBar ? "Click modules below to put them on it" : "The LG only shows the desktop pill while unlinked"; color: face.c.on_surface_variant || "grey"; font.family: face.font; font.pixelSize: 11 }
                }
                Switch { anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                    checked: face.st.lgBar; onToggled: face.set("lgBar", !face.st.lgBar) }
            }
            Flow {
                visible: face.st.lgBar
                x: 14; width: parent.width - 28
                spacing: 4
                Repeater {
                    model: M.LIST
                    Rectangle {
                        id: lc
                        required property var modelData
                        readonly property bool on: face.st.lgModules.indexOf(modelData.id) >= 0
                        width: lct.implicitWidth + 18; height: 26; radius: 8
                        color: on ? Qt.alpha(face.c.primary || "#888", 0.25) : "transparent"
                        border.width: 1; border.color: Qt.alpha(face.c.outline || "#888", on ? 0.6 : 0.25)
                        Text { id: lct; anchors.centerIn: parent; text: String.fromCodePoint(lc.modelData.glyph) + "  " + lc.modelData.name; font.family: face.mono; font.pixelSize: 11; color: lc.on ? face.c.on_surface : face.c.on_surface_variant }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: face.set("lgModules", lc.on ? face.st.lgModules.filter(x => x !== lc.modelData.id) : face.st.lgModules.concat([lc.modelData.id]))
                        }
                    }
                }
            }
            Item {
                width: parent.width; height: 40
                Column {
                    x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Text { text: "Show notifications in the bar"; color: face.c.on_surface || "white"; font.family: face.font; font.pixelSize: 14 }
                    Text { text: face.st.notifications.server ? "menubar shows popups and keeps a history" : "Off: mako shows them, as before"; color: face.c.on_surface_variant || "grey"; font.family: face.font; font.pixelSize: 11 }
                }
                Switch {
                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                    checked: face.st.notifications.server
                    onToggled: {
                        const on = !face.st.notifications.server
                        // only one program can own the notification bus: stop mako first, start it again when switching back
                        Quickshell.execDetached(["sh", "-c", on ? "pkill -x mako; true" : "sleep 1; pgrep -x mako >/dev/null || setsid -f mako"])
                        face.set("notifications", Object.assign({}, face.st.notifications, { server: on }))
                    }
                }
            }
        }
    }

    Component {
        id: heading
        Item {
            property var entry: ({})
            height: 28
            Text {
                x: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 4
                text: parent.entry.kind === "divider" ? "RIGHT SIDE" : "OFF"
                font.family: face.font; font.pixelSize: 10; font.letterSpacing: 1.2
                color: face.c.on_surface_variant || "grey"
            }
        }
    }
    Component {
        id: modRow
        Rectangle {
            id: r
            property var entry: ({})
            readonly property var m: M.byId(entry.id || "") || ({})
            readonly property bool sel: entry.id === face.current
            height: 44; radius: 10
            color: sel ? Qt.alpha(face.c.primary || "#888", 0.16) : rm.containsMouse ? Qt.alpha(face.c.surface_container_high || "#333", 0.6) : "transparent"
            border.width: sel ? 1 : 0
            border.color: Qt.alpha(face.c.primary || "#888", 0.5)
            opacity: entry.on ? 1 : 0.6
            MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; onClicked: face.current = r.entry.id }
            Glyph { x: 14; width: 22; anchors.verticalCenter: parent.verticalCenter; cp: r.m.glyph || 0; horizontalAlignment: Text.AlignHCenter }
            Column {
                x: 48; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                Text { text: r.m.name || ""; color: face.c.on_surface || "white"; font.family: face.font; font.pixelSize: 14 }
                Text { text: r.m.note || ""; color: face.c.on_surface_variant || "grey"; font.family: face.font; font.pixelSize: 11 }
            }
            Row {
                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                spacing: 4
                Arrow { visible: r.entry.on && (rm.containsMouse || r.sel); cp: 0xF005D; onClicked: { face.current = r.entry.id; face.save(S.move(face.st, r.entry.id, -1)) } }
                Arrow { visible: r.entry.on && (rm.containsMouse || r.sel); cp: 0xF0045; onClicked: { face.current = r.entry.id; face.save(S.move(face.st, r.entry.id, 1)) } }
                Item { width: 6; height: 1 }
                Switch { anchors.verticalCenter: parent.verticalCenter; checked: !!r.entry.on; onToggled: { face.current = r.entry.id; face.save(S.toggle(face.st, r.entry.id)) } }
            }
        }
    }
}
