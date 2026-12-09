// The bar on one monitor: two groups of pills (left / right), each pill loaded from modules/<id>/Pill.qml,
// plus spacers, flexible spacers and separators wherever settings put them.
// One full-screen layer per monitor draws the bar's glass, the screen frame and the open panel as one shape
// (Backdrop + Drawer), so panels melt out of the bar. While nothing is open the input mask is just the bar strip;
// while a panel is open the whole screen takes clicks (outside the panel = close). Zones.qml reserves the space.
// The order and what's shown come from Config.bars[<this monitor>] (settings.json "bars").
// Edit mode (Edit.active): slots wiggle and get a – badge (a hidden module, a spacer and a flexible space show as gray placeholders); one mouse area over the whole bar takes every press, so
// pills don't open, and starts drags; the slot being dragged leaves its group and a gap opens where it would land.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import "../lib/modules.js" as Modules

PanelWindow {
    id: bar
    required property var modelData
    screen: modelData
    readonly property string screenName: modelData?.name ?? ""   // ?.: the screen object goes first on unplug
    readonly property var layout: Config.bars[screenName] || ({ left: [], right: [] })
    readonly property var leftIds: layout.left
    readonly property var rightIds: layout.right
    // with flexible spacers on the bar they own the free space (KDE-style); without, it all sits in the middle
    // (the stretch being dragged doesn't count: it is out of the row, so the middle fills in meanwhile)
    readonly property bool hasStretch: {
        const has = (ids, side) => ids.some((id, i) => id === "stretch" && !(lifted && lifted.side === side && lifted.index === i))
        return has(leftIds, "left") || has(rightIds, "right")
    }
    // the dev copy has no exclusive zone, so next to the real bar it sits one bar-height down; and the overview's
    // workspace pill (linked desktops, unlinked) keeps the top of its monitor, so the bar starts below it
    readonly property real yOff: (Config.dev ? Config.barHeight : 0) + Hypr.linkBarHeight(screenName)
    // the look (settings.json "bar"): style strip | pills, the screen frame (strip only)
    readonly property var look: Config.settings.bar || ({ style: "strip", frame: true, glass: 0.82 })
    readonly property bool strip: look.style !== "pills"
    readonly property int frame: strip && look.frame ? 8 : 0
    readonly property var base: ({ W: content.width, H: content.height, barH: Config.barHeight, frame: bar.frame, inner: 16,
                                   fillet: bar.strip ? 14 : 10, radius: 18, drop: bar.strip ? 0 : 12 * Config.barScale, style: bar.strip ? "strip" : "pills" })

    // ---- edit mode ----
    // false when Edit failed to load (seen after a hot reload): every Edit.active binding then threw and kept `true`,
    // so the bar wiggled and the shield swallowed every click with nothing able to leave edit mode
    readonly property bool editing: typeof Edit !== "undefined" && Edit.active
    readonly property var drag: editing ? Edit.drag : null
    readonly property var lifted: drag && drag.from && drag.from.mon === screenName ? drag.from : null
    readonly property var gap: drag && drag.target && drag.target.kind === "bar" && drag.target.mon === screenName ? drag.target : null
    // drag.w is in screen pixels, the row's layout in its own (zoomed) units
    readonly property real gapW: drag ? drag.w / Config.barScale + 6 : 0
    Component.onCompleted: Edit.register(screenName, bar)
    Component.onDestruction: Edit.unregister(screenName, bar)

    // Every slot but the lifted one, in settings order, so dropIndex's index is an index into the settings list.
    // A hidden slot (pill with shown: false) has no place on screen: it takes the centre of the visible slot before it
    // (or -Infinity at the start of its group), so the drop index always lands on a visible slot or the group's end.
    function slotGeometry() {
        const slots = []
        const add = (rep, side) => {
            let last = -Infinity
            for (let i = 0; i < rep.count; i++) {
                const it = rep.itemAt(i)
                if (!it || it.isLifted) continue
                if (it.visible) last = rowBox.s * (row.x + it.x + it.width / 2)
                slots.push({ side: side, center: last })
            }
        }
        add(leftRep, "left")
        add(rightRep, "right")
        return { slots: slots, midX: rowBox.s * (row.x + mid.x + mid.width / 2) }
    }
    // the visible slot under a bar-local x: { side, index, id, w, x } or null (index = settings / Repeater index);
    // x and w are screen pixels, the row lays out in zoomed units
    function slotAt(x) {
        const lx = x / rowBox.s
        const reps = [[leftRep, "left"], [rightRep, "right"]]
        for (const [rep, side] of reps)
            for (let i = 0; i < rep.count; i++) {
                const it = rep.itemAt(i)
                if (it && it.visible && lx >= row.x + it.x && lx < row.x + it.x + it.width)
                    return { side: side, index: i, id: it.modelData, w: it.width * rowBox.s, x: rowBox.s * (row.x + it.x) }
            }
        return null
    }

    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: Config.dev ? "menubar-dev" : "menubar"
    WlrLayershell.keyboardFocus: drawer.open && !Config.dev ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: Region { x: 0; y: bar.yOff; width: bar.width; height: drawer.active ? bar.height - bar.yOff : Config.barHeight }

    // One slot: a module's pill, or a spacer / flexible spacer / separator (Modules.EXTRAS).
    component Slot: Loader {
        id: slot
        required property string modelData
        required property int index
        property string side: "left"
        readonly property bool isExtra: modelData === "spacer" || modelData === "stretch" || modelData === "separator"
        // edit mode: a module with nothing to show (item.shown false) stays on the bar as a gray chip (name and icon on it), spacers as a gray bar
        readonly property bool hiddenMod: !isExtra && !!item && !item.shown
        readonly property bool ph: bar.editing && !isLifted && (hiddenMod || modelData === "spacer" || modelData === "stretch")
        readonly property bool isLifted: !!bar.lifted && bar.lifted.side === side && bar.lifted.index === index
        // index among the slots still in the group (the lifted one is out)
        readonly property int restIndex: bar.lifted && bar.lifted.side === side && bar.lifted.index < index ? index - 1 : index
        readonly property bool gapBefore: !!bar.gap && bar.gap.side === side && bar.gap.index === restIndex
        Layout.alignment: Qt.AlignVCenter
        Layout.fillWidth: modelData === "stretch"
        Layout.leftMargin: gapBefore ? bar.gapW : 0
        Behavior on Layout.leftMargin { Anim { kind: "spatialFast" } }
        // follow the pill's own (animated) width rather than letting the layout resize it
        Layout.preferredWidth: modelData === "stretch" ? 0 : ph && hiddenMod ? phChip.implicitWidth : item ? (item.slotWidth !== undefined ? item.slotWidth : item.width) : 0
        sourceComponent: modelData === "spacer" ? spacerC : modelData === "separator" ? sepC : modelData === "stretch" ? stretchC : null
        Component.onCompleted: if (!isExtra) setSource(Qt.resolvedUrl("../modules/" + modelData + "/Pill.qml"),
                                                       { moduleId: modelData, screenName: bar.screenName })
        visible: status === Loader.Ready && !!item && (isExtra || item.shown || bar.editing) && !isLifted
        // the hidden module's own (empty) pill stays out of sight; the placeholder stands in for it
        // always on and computed (not when:-gated): restoring a remembered value left a pill added mid-edit invisible
        Binding { target: slot.item; property: "visible"; value: !(slot.ph && slot.hiddenMod); when: !!slot.item }

        // wiggle, out of step with the neighbours
        SequentialAnimation on rotation {
            running: bar.editing && !slot.isLifted && slot.modelData !== "stretch" && Config.settings.edit.wiggle   // a 1000 px slot would swing its badge
            loops: Animation.Infinite
            NumberAnimation { to: 1.4; duration: 120 + (slot.index * 37) % 60; easing.type: Easing.InOutSine }
            NumberAnimation { to: -1.4; duration: 120 + (slot.index * 53) % 60; easing.type: Easing.InOutSine }
            onRunningChanged: if (!running) slot.rotation = 0
        }
        // placeholder: a hidden module's gray chip, or a spacer / the flexible space as a solid gray bar (full slot width)
        Rectangle {
            id: phChip
            visible: slot.ph
            anchors.verticalCenter: parent.verticalCenter
            width: slot.hiddenMod ? implicitWidth : parent.width
            height: 28
            implicitWidth: phRow.implicitWidth + 24
            radius: 10
            color: Qt.alpha(Config.colors.on_surface, 0.35)   // the same gray for both
            border.width: 1
            border.color: Qt.alpha(Config.colors.on_surface, 0.2)
            Row {
                id: phRow
                visible: slot.hiddenMod
                anchors.centerIn: parent
                spacing: 6
                Label { visible: !!phChip.mod && !!phChip.mod.glyph; text: phChip.mod && phChip.mod.glyph ? String.fromCodePoint(phChip.mod.glyph) : "" }
                Label { text: phChip.mod ? phChip.mod.name : slot.modelData; size: 12 }
            }
            readonly property var mod: Modules.byId(slot.modelData)
        }
        // the – badge (the bar's edit shield handles its press)
        Rectangle {
            visible: bar.editing
            x: -5; y: -4; z: 5
            width: 14; height: 14; radius: 7
            color: Config.colors.error
            Text { anchors.centerIn: parent; text: "−"; color: Config.colors.surface; font.pixelSize: 12; font.bold: true }
        }
    }
    Component { id: spacerC; Item { width: 16; height: 28 } }
    Component { id: stretchC; Item { width: 0; height: 28 } }
    // a separator is a sliver of pill (same dark base and outline), so it shows on light wallpapers too
    // in the strip a separator is a hairline; between floating pills, a sliver of pill (same glass and outline)
    Component { id: sepC; Item { width: bar.strip ? 1 : 4; height: 28; Rectangle { anchors.centerIn: parent
                width: bar.strip ? 1 : 4; height: bar.strip ? 16 : 18; radius: bar.strip ? 0 : 2
                color: bar.strip ? Qt.alpha(Config.colors.on_surface, 0.15) : Qt.alpha(Config.colors.surface, bar.look.glass)
                border.width: bar.strip || !bar.look.outline ? 0 : 1; border.color: Qt.alpha(Config.colors.primary, 0.45) } } }

    // everything below is in `content`: the window minus the dev copy's offset
    Item {
    id: content
    y: bar.yOff
    width: bar.width
    height: bar.height - bar.yOff

    Backdrop { anchors.fill: parent; geo: drawer.geo }
    // while a panel is open: a click anywhere but a pill or the panel closes it (and is eaten, like Plasma's popups)
    MouseArea {
        anchors.fill: parent
        enabled: drawer.active
        acceptedButtons: Qt.AllButtons
        onPressed: Ui.close()
        onWheel: {}
    }

    // left slots, the middle, right slots; a trailing gap after a group when the drop lands at its end
    // the whole row zooms as one (settings.json bar.scale): laid out at 1x in a box that is 1/scale as wide,
    // so everything that crosses the transform (drop slots, badge hits, dropdown anchors) multiplies by rowBox.s
    Item {
    id: rowBox
    readonly property real s: Config.barScale
    x: 0; y: 6 * s
    width: content.width / s; height: 28
    scale: s
    transformOrigin: Item.TopLeft
    RowLayout {
        id: row
        anchors { left: parent.left; right: parent.right; leftMargin: 11; rightMargin: 11 }
        y: 0
        height: 28
        spacing: 6
        Repeater { id: leftRep; model: bar.leftIds; Slot { side: "left" } }
        Item {
            readonly property bool on: !!bar.gap && bar.gap.side === "left" && bar.gap.index >= leftRep.count - (bar.lifted && bar.lifted.side === "left" ? 1 : 0)
            Layout.preferredWidth: on ? bar.gapW - 6 : 0
            visible: Layout.preferredWidth > 0.5
            Behavior on Layout.preferredWidth { Anim { kind: "spatialFast" } }
        }
        Item { id: mid; Layout.fillWidth: !bar.hasStretch; Layout.preferredWidth: 0 }
        Repeater { id: rightRep; model: bar.rightIds; Slot { side: "right" } }
        Item {
            readonly property bool on: !!bar.gap && bar.gap.side === "right" && bar.gap.index >= rightRep.count - (bar.lifted && bar.lifted.side === "right" ? 1 : 0)
            Layout.preferredWidth: on ? bar.gapW - 6 : 0
            visible: Layout.preferredWidth > 0.5
            Behavior on Layout.preferredWidth { Anim { kind: "spatialFast" } }
        }
    }
    }

    // Edit shield: over everything while editing. Press on a badge removes; press-and-move drags. It never hides during
    // a drag, so it keeps the pointer grab even when the pointer goes onto the other monitor. It takes every button,
    // the wheel and hover too, so nothing reaches the pills (right-click menus, wheel volume, hover highlights).
    Drawer { id: drawer; anchors.fill: parent; screenName: bar.screenName; base: bar.base }

    MouseArea {
        id: shield
        x: 0; y: 0; width: parent.width; height: Config.barHeight
        z: 10
        enabled: bar.editing
        visible: bar.editing
        preventStealing: true
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        property var pressed: null
        property bool started: false   // this press began an Edit drag (so an Esc cancel is not followed by a new begin)
        property real px: 0
        property real py: 0
        function gx(x) { return bar.screen.x + x }
        function gy(y) { return bar.screen.y + bar.yOff + y }
        // the slot whose – badge is under (x, y): the badge sits at the slot's top-left corner, 5 px outside it (bar y 2..16)
        function badgeAt(x, y) {
            const b = y < 16 * rowBox.s ? bar.slotAt(x + 5 * rowBox.s) : null
            return b && x < b.x + 9 * rowBox.s ? b : null
        }
        property bool onBadge: false
        cursorShape: onBadge && !Edit.drag ? Qt.PointingHandCursor : Qt.ArrowCursor
        onExited: onBadge = false
        onWheel: w => w.accepted = true
        onPressed: m => {
            if (m.button !== Qt.LeftButton) return   // another button mid-drag must not drop the left press
            pressed = null
            started = false
            const b = badgeAt(m.x, m.y)
            if (b) { Edit.removeAt(bar.screenName, b.side, b.index); onBadge = !!badgeAt(m.x, m.y); return }
            pressed = bar.slotAt(m.x)
            px = m.x; py = m.y
        }
        onPositionChanged: m => {
            onBadge = !!badgeAt(m.x, m.y)
            if (!pressed) return
            if (started && !Edit.drag) return   // cancelled (Esc): stay out until the button is released
            if (!Edit.drag && Math.abs(m.x - px) + Math.abs(m.y - py) > 6) {
                // the flexible space can be hundreds of px wide: drag it as a small chip
                const w = pressed.id === "stretch" ? 48 : pressed.w
                started = true
                Edit.begin(pressed.id, { mon: bar.screenName, side: pressed.side, index: pressed.index }, w, gx(m.x), gy(m.y))
            } else if (Edit.drag) Edit.track(gx(m.x), gy(m.y))
        }
        onReleased: m => {
            if (m.button !== Qt.LeftButton) return
            if (pressed && Edit.drag) Edit.finish()
            started = false
            pressed = null
        }
        onCanceled: { if (pressed && Edit.drag) Edit.cancel(); started = false; pressed = null }
    }
    }
}
