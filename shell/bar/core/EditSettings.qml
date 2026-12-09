// The edit panel's right half: every bar setting, label on the left and its control on the right. The look settings are
// shared by every bar (settings.json `bar`); "Bars on" says which screens get one (through Edit, so Undo covers it).
// The rows scroll when the panel is capped short.
import QtQuick
import Quickshell
import qs.services
import "../lib/settings.js" as Settings

Item {
    id: root
    required property string mon
    readonly property var c: Config.colors
    readonly property var look: Config.settings.bar

    // one 38 px settings row; a row that doesn't apply right now is dimmed and says why under its label
    component SetRow: Item {
        id: row
        property string label
        property string hint
        property bool can: true
        property real labelWidth: width - 60
        width: parent.width
        height: 38
        opacity: can ? 1 : 0.4
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: row.labelWidth
            Text {
                width: parent.width; elide: Text.ElideRight; text: row.label
                font.family: Config.font; font.pixelSize: Math.round(14 * Config.spotlightTextScale)
                color: root.c.on_surface
            }
            Text {
                visible: !row.can && !!row.hint
                width: parent.width; elide: Text.ElideRight; text: row.hint
                font.family: Config.font; font.pixelSize: Math.round(11 * Config.spotlightTextScale)
                color: root.c.on_surface_variant
            }
        }
    }

    // a section header as in Spotlight's result list
    component Header: Text {
        height: 32
        verticalAlignment: Text.AlignBottom
        bottomPadding: 6
        text: ""
        font.family: Config.font
        font.pixelSize: Math.round(11 * Config.spotlightTextScale)
        font.letterSpacing: 1
        font.weight: Font.DemiBold
        font.capitalization: Font.AllUppercase
        color: root.c.on_surface_variant
        opacity: 0.7
    }

    Flickable {
        id: flick
        width: parent.width
        height: parent.height
        clip: true
        contentHeight: col.implicitHeight
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: flick.width
            spacing: 2

            Header { text: "Look" }

            SetRow {
                label: "Style"
                Row {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Btn { text: "Glass strip"; checked: root.look.style === "strip"; onClicked: Config.set("bar.style", "strip") }
                    Btn { text: "Separate pills"; checked: root.look.style === "pills"; onClicked: Config.set("bar.style", "pills") }
                }
            }
            SetRow {
                label: "Position"
                Row {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Repeater {
                        model: [["top", "Top"], ["bottom", "Bottom"], ["left", "Left"], ["right", "Right"]]
                        // a wrapper so a disabled button can still show why on hover (a disabled Btn gets no hover)
                        Item {
                            id: pos
                            required property var modelData
                            readonly property bool can: Settings.POSITIONS.indexOf(modelData[0]) >= 0
                            width: pb.width; height: pb.height
                            Btn {
                                id: pb
                                enabled: pos.can
                                opacity: pos.can ? 1 : 0.4
                                text: pos.modelData[1]
                                checked: root.look.position === pos.modelData[0]
                                onClicked: Config.set("bar.position", pos.modelData[0])
                            }
                            HoverHandler { id: posHover }
                            Tip { show: posHover.hovered && !pos.can; text: "coming soon" }
                        }
                    }
                }
            }
            SetRow {
                label: "Opacity"
                Slider {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    width: 200
                    from: 0.35; to: 1; step: 0.05
                    value: root.look.glass
                    onMoved: v => Config.set("bar.glass", Math.round(v * 100) / 100)
                }
            }
            SetRow {
                label: "Scale"
                Slider {
                    id: scaleSlider
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    width: 200
                    from: 0.8; to: 1.5; step: 0.05
                    // the bar relayouts on every scale change, so a drag only moves the knob and the number; the
                    // setting is written once, on release (a wheel step releases at once)
                    property real pending: -1
                    readonly property real shown: pending >= 0 ? pending : root.look.scale
                    value: shown
                    suffix: Math.round(shown * 100) + "%"
                    onMoved: v => pending = Math.round(v * 20) / 20
                    onReleased: {
                        if (pending < 0) return
                        const v = pending
                        pending = -1
                        if (v !== root.look.scale) Config.set("bar.scale", v)
                    }
                }
            }
            SetRow {
                // the frame hangs off the strip, so it only exists in that style
                label: "Frame around the screen"
                hint: "only with the glass strip"
                can: root.look.style === "strip"
                Toggle {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    enabled: parent.can
                    checked: root.look.frame
                    onToggled: if (parent.can) Config.set("bar.frame", !root.look.frame)
                }
            }
            SetRow {
                // separate pills only (the glass strip's pills are flat)
                label: "Outlines around pills"
                hint: "only with separate pills"
                can: root.look.style === "pills"
                Toggle {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    enabled: parent.can
                    checked: root.look.outline
                    onToggled: if (parent.can) Config.set("bar.outline", !root.look.outline)
                }
            }

            Header { text: "Windows" }

            SetRow {
                label: "Border thickness"
                Slider {
                    id: borderSlider
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    width: 200
                    from: 0; to: 10; step: 1
                    // the border follows the knob live; the file is written once, on release
                    property int pending: -1
                    readonly property int shown: pending >= 0 ? pending : Hypr.borderSize
                    value: shown
                    suffix: shown + " px"
                    onMoved: v => { const n = Math.round(v); if (n !== shown) { pending = n; Hypr.applyBorder(n) } }
                    onReleased: {
                        if (pending < 0) return
                        const n = pending
                        pending = -1
                        Hypr.setBorder(n)
                    }
                }
            }

            Header { text: "Bars on" }

            Repeater {
                model: Quickshell.screens
                SetRow {
                    id: screenRow
                    required property var modelData
                    label: (Config.settings.monitorNames[modelData.name] || modelData.model || modelData.name) + "  ·  " + modelData.name
                    Toggle {
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        // what is drawn (a fallback bar counts); the write goes to the key that screen's bar is stored under
                        checked: !!Config.bars[screenRow.modelData.name]
                        onToggled: Edit.setBar(screenRow.modelData.name, !checked)
                    }
                }
            }

            Header { text: "Behaviour" }

            SetRow {
                label: "Notifications in the bar"
                Toggle {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    checked: Config.settings.notifications.server
                    onToggled: {
                        const on = !Config.settings.notifications.server
                        // only one program can own the notification bus: stop mako first, start it again when switching back
                        Quickshell.execDetached(["sh", "-c", on ? "pkill -x mako; true" : "sleep 1; pgrep -x mako >/dev/null || setsid -f mako"])
                        Config.set("notifications.server", on)
                    }
                }
            }
            SetRow {
                label: "Wiggle while editing"
                Toggle {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    checked: Config.settings.edit.wiggle
                    onToggled: Config.set("edit.wiggle", !Config.settings.edit.wiggle)
                }
            }
        }
    }
}
