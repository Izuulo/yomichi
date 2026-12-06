// Bar Settings face (menubar's Spotlight plugin; symlinked into spotlight/plugins/menubar). Grows to 70 % of the screen.
// Left, top: the selected monitor's desktop (the current wallpaper) with its bar drawn like menubar draws it.
// Left, below: "On this bar" — every slot in order (left group, the middle, right group) with ↑ ↓ to move it (stepping
// over the middle moves it to the other side) and ✕ to take it off; "Modules" — a switch per module, and buttons that add a
// spacer, a flexible spacer or a separator (KDE's panel spacers). Right: every monitor (pick one to edit, switch its bar
// on / off) and the notification server switch.
// Edits ~/.config/menubar/settings.json (or $MENUBAR_SETTINGS); menubar watches the file and applies it live.
// The desktop preview is its own layer (`desk`) so widgets can be placed on it later.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "settings.js" as S
import "modules.js" as M

FocusScope {
    id: face
    property var api: null
    readonly property var c: api ? api.colors : ({})
    readonly property string font: api ? api.font : ""
    readonly property string mono: api ? api.monoFont : "JetBrainsMono Nerd Font"
    readonly property string home: Quickshell.env("HOME")
    readonly property string path: Quickshell.env("MENUBAR_SETTINGS") || home + "/.config/menubar/settings.json"
    readonly property string wallpaper: "file://" + home + "/.cache/hypr-wallpaper-current"
    property real screenW: Screen.width || 2560
    property real screenH: Screen.height || 1440
    implicitWidth: Math.round(screenW * 0.7)
    implicitHeight: Math.round(screenH * 0.7) - 57
    focus: true

    // ---- monitors (hyprctl) ----
    property var monitors: []
    property string mon: ""                       // the monitor being edited
    readonly property var monInfo: monitors.find(m => m.name === mon) || ({ width: 2560, height: 1440 })
    Process {
        running: true
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    // logical size: rotated monitors (transform 1/3/5/7) swap width and height
                    const m = JSON.parse(text).map(x => Object.assign({}, x, (x.transform % 2) ? { width: x.height, height: x.width } : {}))
                                              .sort((a, b) => a.x - b.x || a.y - b.y)
                    face.monitors = m
                    if (!face.mon && m.length) face.mon = (m.find(x => x.focused) || m[0]).name
                } catch (e) {}
            }
        }
    }

    // ---- settings ----
    property var raw: null
    readonly property var st: S.normalize(raw, mon)
    FileView {
        id: fv
        path: face.path
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { face.raw = JSON.parse(text()) } catch (e) {} }
    }
    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", face.path.replace(/\/[^/]*$/, "")])
    function save(n) { raw = S.normalize(n, mon); fv.setText(JSON.stringify(raw, null, 2) + "\n") }

    // ---- the bar being edited ----
    readonly property var bar: st.bars[mon] || null
    readonly property real k: Math.min(1, desk.width / monInfo.width * 1.5)   // preview scale: a bit bigger than true size, to stay readable
    // every slot in order, with the middle between the groups: { side, index, id } | { mid: true }
    readonly property var slots: !bar ? [] : bar.left.map((id, i) => ({ side: "left", index: i, id: id }))
                                             .concat([{ mid: true }], bar.right.map((id, i) => ({ side: "right", index: i, id: id })))
    readonly property bool hasStretch: !!bar && (bar.left.indexOf("stretch") >= 0 || bar.right.indexOf("stretch") >= 0)
    property string hoverKey: ""                  // "left:2" while that row is hovered: its slot lights up in the preview
    function info(id) { return M.byId(id) || M.extra(id) || ({ id: id || "", name: id || "", note: "" }) }
    function onBar(id) { return !!bar && (bar.left.indexOf(id) >= 0 || bar.right.indexOf(id) >= 0) }
    readonly property var extraGlyph: ({ spacer: "\u2423", stretch: "\u2194", separator: "\u2502" })

    property string now: Qt.formatDateTime(new Date(), "ddd dd MMM   HH:mm")
    Timer { interval: 10000; running: true; repeat: true; onTriggered: face.now = Qt.formatDateTime(new Date(), "ddd dd MMM   HH:mm") }

    // ---- pieces ----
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
    component Caption: Text {
        font.family: face.font; font.pixelSize: 11; font.letterSpacing: 1.2; font.weight: Font.DemiBold
        color: face.c.on_surface_variant || "grey"
    }
    // a small round icon button (↑ ↓ ✕)
    component Tiny: Rectangle {
        id: tb
        property int cp: 0
        property bool enabled: true
        signal clicked()
        width: 28; height: 28; radius: 14
        color: tm.containsMouse && enabled ? Qt.alpha(face.c.on_surface || "white", 0.14) : "transparent"
        opacity: enabled ? 1 : 0.25
        Glyph { anchors.centerIn: parent; cp: tb.cp; font.pixelSize: 14 }
        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; enabled: tb.enabled; cursorShape: Qt.PointingHandCursor; onClicked: tb.clicked() }
    }
    // the icon a slot shows in the lists: the module's glyph, or a sign for a spacer / separator
    component SlotIcon: Item {
        property string sid: ""
        width: 22; height: 22
        Glyph { anchors.centerIn: parent; visible: !!M.byId(parent.sid); cp: M.byId(parent.sid) ? M.byId(parent.sid).glyph : 0 }
        Text {
            anchors.centerIn: parent; visible: !!M.extra(parent.sid)
            text: face.extraGlyph[parent.sid] || ""; font.family: face.font; font.pixelSize: 16; font.weight: Font.Bold
            color: face.c.primary || "white"
        }
    }

    // ---- left: desktop preview + lists ----
    Item {
        id: stage
        x: 20; y: 20
        width: face.width - 40 - side.width - 20
        height: face.height - 40

        ClippingRectangle {
            id: desk
            readonly property real aspect: face.monInfo.height / face.monInfo.width
            x: Math.round((stage.width - width) / 2)
            width: Math.min(stage.width, stage.height * 0.42 / aspect)
            height: width * aspect
            radius: 16
            color: Qt.alpha(face.c.on_surface || "white", 0.06)
            border.width: 1
            border.color: Qt.alpha(face.c.on_surface || "white", 0.12)
            Image {
                anchors.fill: parent
                source: face.wallpaper
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                sourceSize.width: 1600
            }
            // the bar, laid out like core/Bar.qml: left slots, the free space, right slots
            RowLayout {
                visible: !!face.bar
                anchors { left: parent.left; right: parent.right; leftMargin: 11 * face.k; rightMargin: 11 * face.k }
                y: 6 * face.k
                height: 28 * face.k
                spacing: 6 * face.k
                Repeater { model: face.bar ? face.bar.left : []; PreviewSlot { side: "left" } }
                Item { Layout.fillWidth: !face.hasStretch; Layout.preferredWidth: 0 }
                Repeater { model: face.bar ? face.bar.right : []; PreviewSlot { side: "right" } }
            }
            Rectangle {   // a monitor without a bar
                visible: !face.bar && face.mon !== ""
                anchors.centerIn: parent
                width: 300; height: 120; radius: 20
                color: Qt.alpha(face.c.surface || "black", 0.82)
                Column {
                    anchors.centerIn: parent
                    spacing: 12
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "No bar on this monitor"; font.family: face.font; font.pixelSize: 14; color: face.c.on_surface || "white" }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: addT.implicitWidth + 32; height: 36; radius: 18
                        color: addM.containsMouse ? Qt.alpha(face.c.on_surface || "white", 0.18) : Qt.alpha(face.c.on_surface || "white", 0.10)
                        Text { id: addT; anchors.centerIn: parent; text: "Add a bar"; font.family: face.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: face.c.on_surface || "white" }
                        MouseArea { id: addM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: face.save(S.setBar(face.st, face.mon, true)) }
                    }
                }
            }
        }

        // ---- "On this bar": the slots in order ----
        Rectangle {
            id: order
            visible: !!face.bar
            y: desk.height + 16
            width: Math.round((stage.width - 16) / 2)
            height: stage.height - y
            radius: 16
            color: Qt.alpha(face.c.on_surface || "white", 0.05)
            Caption { x: 16; y: 14; text: "ON THIS BAR  ·  " + "LEFT TO RIGHT" }
            ListView {
                id: orderList
                x: 8; y: 38
                width: parent.width - 16; height: parent.height - y - 8
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: face.slots
                delegate: Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property string key: modelData.mid ? "" : modelData.side + ":" + modelData.index
                    width: orderList.width
                    height: modelData.mid ? 34 : 44
                    // the middle: the free space between the left and right groups
                    Item {
                        visible: !!row.modelData.mid
                        anchors.fill: parent
                        Rectangle { x: 10; width: parent.width - 20; height: 1; anchors.verticalCenter: parent.verticalCenter; color: Qt.alpha(face.c.primary || "white", 0.5) }
                        Rectangle {
                            anchors.centerIn: parent
                            width: midT.implicitWidth + 20; height: 20; radius: 10
                            color: face.c.surface_container || face.c.surface || "black"
                            Text { id: midT; anchors.centerIn: parent; text: (face.hasStretch ? "middle" : "free space") + "  ·  left above, right below"; font.family: face.font; font.pixelSize: 11; color: face.c.primary || "white" }
                        }
                    }
                    Rectangle {
                        visible: !row.modelData.mid
                        anchors { fill: parent; topMargin: 2; bottomMargin: 2 }
                        radius: 12
                        color: rm.containsMouse ? Qt.alpha(face.c.on_surface || "white", 0.08) : "transparent"
                        MouseArea {
                            id: rm; anchors.fill: parent; hoverEnabled: true
                            onContainsMouseChanged: face.hoverKey = containsMouse ? row.key : face.hoverKey === row.key ? "" : face.hoverKey
                        }
                        SlotIcon { id: ic; x: 10; anchors.verticalCenter: parent.verticalCenter; sid: row.modelData.id || "" }
                        Column {
                            anchors { left: ic.right; leftMargin: 12; right: btns.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                            spacing: 1
                            Text { width: parent.width; elide: Text.ElideRight; text: face.info(row.modelData.id).name; font.family: face.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: face.c.on_surface || "white" }
                            Text { width: parent.width; elide: Text.ElideRight; text: face.info(row.modelData.id).note; font.family: face.font; font.pixelSize: 11; color: face.c.on_surface_variant || "grey" }
                        }
                        Row {
                            id: btns
                            anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                            spacing: 2
                            Tiny { cp: 0xF0143; enabled: row.index > 0
                                   onClicked: face.save(S.move(face.st, face.mon, row.modelData.side, row.modelData.index, -1)) }
                            Tiny { cp: 0xF0140; enabled: row.index < face.slots.length - 1
                                   onClicked: face.save(S.move(face.st, face.mon, row.modelData.side, row.modelData.index, 1)) }
                            Tiny { cp: 0xF0156
                                   onClicked: { face.hoverKey = ""; face.save(S.removeAt(face.st, face.mon, row.modelData.side, row.modelData.index)) } }
                        }
                    }
                }
            }
        }

        // ---- "Modules": a switch each, and the spacers to add ----
        Rectangle {
            id: picker
            visible: !!face.bar
            x: order.width + 16
            y: order.y
            width: stage.width - x
            height: order.height
            radius: 16
            color: Qt.alpha(face.c.on_surface || "white", 0.05)
            Caption { x: 16; y: 14; text: "MODULES" }
            Flickable {
                x: 8; y: 38
                width: parent.width - 16; height: parent.height - y - 8
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentHeight: pickCol.implicitHeight
                Column {
                    id: pickCol
                    width: parent.width
                    Repeater {
                        model: M.LIST
                        Item {
                            id: mrow
                            required property var modelData
                            readonly property bool on: face.onBar(modelData.id)
                            width: pickCol.width; height: 44
                            Rectangle {
                                anchors { fill: parent; topMargin: 2; bottomMargin: 2 }
                                radius: 12
                                color: mm.containsMouse ? Qt.alpha(face.c.on_surface || "white", 0.08) : "transparent"
                                MouseArea { id: mm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: face.save(S.setModule(face.st, face.mon, mrow.modelData.id, !mrow.on)) }
                                SlotIcon { id: mic; x: 10; anchors.verticalCenter: parent.verticalCenter; sid: mrow.modelData.id; opacity: mrow.on ? 1 : 0.5 }
                                Column {
                                    anchors { left: mic.right; leftMargin: 12; right: msw.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                    spacing: 1
                                    Text { width: parent.width; elide: Text.ElideRight; text: mrow.modelData.name; font.family: face.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: face.c.on_surface || "white" }
                                    Text { width: parent.width; elide: Text.ElideRight; text: mrow.modelData.note; font.family: face.font; font.pixelSize: 11; color: face.c.on_surface_variant || "grey" }
                                }
                                Switch {
                                    id: msw
                                    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                    checked: mrow.on
                                    onToggled: face.save(S.setModule(face.st, face.mon, mrow.modelData.id, !mrow.on))
                                }
                            }
                        }
                    }
                    Item { width: 1; height: 14 }
                    Caption { x: 8; text: "ADD" }
                    Item { width: 1; height: 8 }
                    Flow {
                        x: 8; width: parent.width - 16
                        spacing: 8
                        Repeater {
                            model: M.EXTRAS
                            Rectangle {
                                id: ab
                                required property var modelData
                                width: abRow.implicitWidth + 28; height: 36; radius: 18
                                color: am.containsMouse ? Qt.alpha(face.c.on_surface || "white", 0.18) : Qt.alpha(face.c.on_surface || "white", 0.10)
                                Row {
                                    id: abRow
                                    anchors.centerIn: parent
                                    spacing: 8
                                    SlotIcon { sid: ab.modelData.id; anchors.verticalCenter: parent.verticalCenter }
                                    Text { anchors.verticalCenter: parent.verticalCenter; text: ab.modelData.name; font.family: face.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: face.c.on_surface || "white" }
                                }
                                MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: { face.save(S.addExtra(face.st, face.mon, ab.modelData.id)); orderList.positionViewAtIndex(face.bar.left.length - 1, ListView.Contain) } }
                            }
                        }
                    }
                    Item { width: 1; height: 8 }
                    Text {
                        x: 8; width: parent.width - 16; wrapMode: Text.Wrap
                        text: "New spacers go at the end of the left group; move them with the arrows. Flexible spacers share the free space (without any, it all sits in the middle): one on each side of a module puts it in the middle of the gap."
                        font.family: face.font; font.pixelSize: 11; color: face.c.on_surface_variant || "grey"
                    }
                    Item { width: 1; height: 8 }
                }
            }
        }
    }

    // one slot of the preview bar: a pill like core/Pill.qml (glyph + sample text), or a spacer / separator
    component PreviewSlot: Item {
        id: ps
        required property string modelData
        required property int index
        property string side: "left"
        readonly property var m: M.byId(modelData)
        readonly property bool lit: face.hoverKey === side + ":" + index
        Layout.alignment: Qt.AlignVCenter
        Layout.fillWidth: modelData === "stretch"
        Layout.preferredWidth: m ? content.implicitWidth + 24 * face.k : modelData === "spacer" ? 16 * face.k : modelData === "separator" ? 4 * face.k : 0
        Layout.preferredHeight: 28 * face.k
        Rectangle {   // the pill
            visible: !!ps.m
            anchors.fill: parent
            radius: 10 * face.k
            color: Qt.alpha(face.c.surface || "black", 0.62)
            border.width: ps.lit ? 2 : 1
            border.color: Qt.alpha(face.c.primary || "white", ps.lit ? 1 : 0.45)
            Row {
                id: content
                anchors.centerIn: parent
                spacing: 7 * face.k
                Glyph { cp: ps.m ? ps.m.glyph : 0; font.pixelSize: 13 * face.k; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    visible: text !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: !ps.m ? "" : ps.m.sample === "CLOCK" ? face.now : ps.m.sample || ""
                    font.family: ps.modelData === "cava" || ps.modelData === "workspaces" ? face.mono : face.font
                    font.pixelSize: 13 * face.k
                    font.weight: Font.DemiBold
                    color: face.c.on_surface || "white"
                }
            }
        }
        Rectangle {   // separator
            visible: ps.modelData === "separator"
            anchors.centerIn: parent; width: 4 * face.k; height: 18 * face.k; radius: 2 * face.k
            color: Qt.alpha(face.c.surface || "black", 0.62)
            border.width: ps.lit ? 2 : 1; border.color: Qt.alpha(face.c.primary || "white", ps.lit ? 1 : 0.45)
        }
        Rectangle {   // spacers are invisible on the real bar; here they show up while their row is hovered
            visible: !ps.m && ps.modelData !== "separator" && ps.lit
            anchors.fill: parent
            radius: 6 * face.k
            color: Qt.alpha(face.c.primary || "white", 0.18)
            border.width: 1; border.color: Qt.alpha(face.c.primary || "white", 0.8)
        }
    }

    // ---- right: monitors + other settings ----
    Column {
        id: side
        x: face.width - width - 20; y: 20
        width: Math.max(320, Math.min(420, face.width * 0.24))
        spacing: 10

        Text { text: "Bar"; font.family: face.font; font.pixelSize: 22; font.weight: Font.Bold; color: face.c.on_surface || "white" }
        Text {
            width: parent.width; wrapMode: Text.Wrap
            text: "Pick a monitor to edit its bar. Switch modules on and off, order them with the arrows, and add spacers and separators."
            font.family: face.font; font.pixelSize: 12; color: face.c.on_surface_variant || "grey"
        }
        Item { width: 1; height: 6 }
        Caption { text: "MONITORS" }
        Repeater {
            model: face.monitors
            Rectangle {
                id: card
                required property var modelData
                readonly property bool sel: modelData.name === face.mon
                readonly property bool hasBar: !!face.st.bars[modelData.name]
                width: side.width; height: 84; radius: 16
                color: sel ? Qt.alpha(face.c.on_surface || "white", 0.12) : cm.containsMouse ? Qt.alpha(face.c.on_surface || "white", 0.08) : Qt.alpha(face.c.on_surface || "white", 0.04)
                border.width: sel ? 1.5 : 0
                border.color: Qt.alpha(face.c.primary || "white", 0.8)
                Behavior on color { ColorAnimation { duration: 120 } }
                MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: face.mon = card.modelData.name }
                ClippingRectangle {
                    id: thumb
                    x: 12; anchors.verticalCenter: parent.verticalCenter
                    height: 60; width: height * card.modelData.width / card.modelData.height
                    radius: 8
                    color: "black"
                    Image { anchors.fill: parent; source: face.wallpaper; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 240 }
                    Rectangle { visible: card.hasBar; x: 3; y: 3; width: parent.width - 6; height: 5; radius: 2.5; color: Qt.alpha(face.c.surface || "black", 0.85) }
                }
                Column {
                    anchors { left: thumb.right; leftMargin: 12; right: bsw.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    spacing: 3
                    Text { width: parent.width; elide: Text.ElideRight; text: card.modelData.model || card.modelData.name; font.family: face.font; font.pixelSize: 14; font.weight: Font.DemiBold; color: face.c.on_surface || "white" }
                    Text { width: parent.width; elide: Text.ElideRight; text: card.modelData.name + "  ·  " + card.modelData.width + "×" + card.modelData.height; font.family: face.font; font.pixelSize: 11; color: face.c.on_surface_variant || "grey" }
                    Text { text: card.hasBar ? "Has a bar" : "No bar"; font.family: face.font; font.pixelSize: 11; color: card.hasBar ? (face.c.primary || "white") : (face.c.on_surface_variant || "grey") }
                }
                Switch {
                    id: bsw
                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                    checked: card.hasBar
                    onToggled: { face.mon = card.modelData.name; face.save(S.setBar(face.st, card.modelData.name, !card.hasBar)) }
                }
            }
        }
        Item { width: 1; height: 10 }
        Caption { text: "NOTIFICATIONS" }
        Rectangle {
            width: side.width; height: 64; radius: 16
            color: Qt.alpha(face.c.on_surface || "white", 0.04)
            Column {
                x: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                width: parent.width - 80
                Text { text: "Show notifications in the bar"; font.family: face.font; font.pixelSize: 14; color: face.c.on_surface || "white" }
                Text { width: parent.width; elide: Text.ElideRight; text: face.st.notifications.server ? "menubar shows popups and keeps a history" : "Off: mako shows them"; font.family: face.font; font.pixelSize: 11; color: face.c.on_surface_variant || "grey" }
            }
            Switch {
                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                checked: face.st.notifications.server
                onToggled: {
                    const on = !face.st.notifications.server
                    // only one program can own the notification bus: stop mako first, start it again when switching back
                    Quickshell.execDetached(["sh", "-c", on ? "pkill -x mako; true" : "sleep 1; pgrep -x mako >/dev/null || setsid -f mako"])
                    const n = JSON.parse(JSON.stringify(face.st))
                    n.notifications.server = on
                    face.save(n)
                }
            }
        }
    }
}
