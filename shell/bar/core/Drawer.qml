// The open panel: modules/<id>/Panel.qml for Ui.openId, and the animated geometry the bar's glass (Backdrop) draws it
// with. Opening grows the panel down out of the bar (from the pill's width), switching pills reshapes the open panel
// to the new one while the content crossfades (two loaders), closing folds it back into the pill. Motion tokens:
// shape on `spatial`, content on `effects`, exits on `emphasizedAccel` (see services/Motion.qml).
import QtQuick
import qs.services
import "../lib/shape.js" as Outline

Item {
    id: d
    required property string screenName
    required property var base          // the static part of the shape geometry (W, H, barH, frame, radii, style)
    readonly property bool open: Ui.openId !== "" && Ui.screen === screenName
    property bool active: false         // drawn: open, or still closing
    property string owner: ""           // "<module>@<screen>" the panel belongs to (kept while closing)

    // animated geometry: panel x/width/height below the bar, and the pill it hangs from (pills style)
    property real px: 0
    property real pw: 0
    property real ph: 0
    property real qx: 0
    property real qw: 0
    property bool animate: false
    property string kind: "spatial"

    readonly property real pillY: 6 * Config.barScale
    readonly property real pillH: 28 * Config.barScale
    readonly property var geo: Object.assign({}, base, {
        pill: active ? { x: qx, y: pillY, w: qw, h: pillH, r: 10 * Config.barScale } : null,
        panel: active ? { x: px, w: pw, h: ph } : null
    })
    // what is really drawn (clamped into the screen), so the content sits exactly in the shape
    readonly property var drawn: Outline.clampPanel(geo) || { x: 0, w: 0, h: 0 }

    // where the panel wants to be: under the pill's centre, sized to the content
    readonly property var cur: la.live ? la : lb.live ? lb : null
    readonly property real wantW: cur ? cur.boxW : 300
    readonly property real wantH: cur ? cur.boxH : 100
    readonly property real maxH: base.H - base.barH - (base.frame > 0 ? base.frame : 0) - 12
    readonly property var goal: Outline.clampPanel(Object.assign({}, base, { snap: true,
        pill: { x: Ui.anchorX, y: pillY, w: Ui.anchorW, h: pillH, r: 10 * Config.barScale },
        panel: { x: Ui.anchorX + Ui.anchorW / 2 - wantW / 2, w: wantW, h: Math.min(wantH + (base.drop || 0), maxH) }
    }))
    onGoalChanged: if (open && active) Qt.callLater(retarget)

    function retarget() {
        if (!open) return
        aX.kind = aW.kind = aH.kind = aQx.kind = aQw.kind = kind
        animate = true
        px = goal.x; pw = goal.w; ph = goal.h
        qx = Ui.anchorX; qw = Ui.anchorW
        kind = "spatialFast"   // later changes (content resizing) are quicker; a new pill sets "spatial" again
    }

    onOpenChanged: {
        if (open) {
            if (!active) {
                animate = false
                qx = Ui.anchorX; qw = Ui.anchorW
                px = Ui.anchorX; pw = Ui.anchorW; ph = 0
                active = true
            }
            owner = Ui.openId + "@" + screenName
            kind = "spatial"
            load()
            retarget()
            scope.forceActiveFocus()
        } else if (active) {
            if (cur) cur.leave()
            aX.kind = aW.kind = aH.kind = aQx.kind = aQw.kind = "emphasizedAccel"
            px = qx; pw = qw; ph = 0
            if (!aH.running) settle()
        }
    }
    function settle() {
        if (open || ph > 0.5) return
        active = false
        animate = false
        owner = ""
        la.unload(); lb.unload()
    }
    Connections {
        target: Ui
        function onOpenIdChanged() { if (d.open && d.active) { d.owner = Ui.openId + "@" + d.screenName; d.kind = "spatial"; d.load() } }
        function onArgChanged() { if (d.open && d.active) { d.kind = "spatial"; d.load() } }
        function onAnchorXChanged() { if (d.open && d.active) { d.kind = "spatial"; Qt.callLater(d.retarget) } }
    }
    readonly property string drawnKey: active && base.style === "pills" ? owner : ""
    onDrawnKeyChanged: Ui.setDrawn(screenName, drawnKey)
    Component.onDestruction: Ui.setDrawn(screenName, "")

    // the new content goes into the idle loader; the old one fades out and unloads
    function load() {
        if (cur && cur.mod === Ui.openId && cur.arg === Ui.arg) return
        const next = cur === la ? lb : la
        const old = cur
        next.enter(Ui.openId, Ui.arg, !old && ph < 1)
        if (old) old.leave()
    }

    Behavior on px { enabled: d.animate; Anim { id: aX } }
    Behavior on pw { enabled: d.animate; Anim { id: aW } }
    Behavior on ph { enabled: d.animate; Anim { id: aH; onRunningChanged: if (!running) d.settle() } }
    // pills style: the pill part jumps to the new pill (sliding it would drag glass over the other pills); the panel
    // stays under it (clampPanel stretches it to cover the pill) and settles on its own curve
    Behavior on qx { enabled: d.animate && d.base.style !== "pills"; Anim { id: aQx } }
    Behavior on qw { enabled: d.animate && d.base.style !== "pills"; Anim { id: aQw } }

    component Slot: Loader {
        id: l
        property string mod: ""
        property string arg: ""
        property bool live: false      // the current content (the other loader is empty or fading out)
        readonly property real boxW: (item ? Math.max(200, item.implicitWidth) : 200) + 32
        readonly property real boxH: (item ? item.implicitHeight : 68) + 32
        x: (box.width - boxW) / 2 + 16
        y: 16 + (d.base.drop || 0)     // pills style: below the stem the panel hangs from
        width: boxW - 24
        height: Math.min(boxH, d.maxH - (d.base.drop || 0)) - 24
        focus: live
        opacity: 0
        function enter(id, a, fresh) {
            fadeOut.stop()
            mod = id; arg = a
            setSource(Qt.resolvedUrl("../modules/" + id + "/Panel.qml"), { screenName: d.screenName, arg: a })
            live = true
            fadeIn.delay = fresh ? 80 : 40
            fadeIn.restart()
        }
        function leave() { live = false; fadeIn.stop(); fadeOut.restart() }
        function unload() { fadeIn.stop(); fadeOut.stop(); live = false; opacity = 0; source = ""; mod = ""; arg = "" }
        SequentialAnimation {
            id: fadeIn
            property int delay: 80
            PauseAnimation { duration: fadeIn.delay }
            Anim { target: l; property: "opacity"; to: 1; kind: "effects" }
        }
        SequentialAnimation {
            id: fadeOut
            Anim { target: l; property: "opacity"; to: 0; kind: "effectsFast"; duration: 90 }
            ScriptAction { script: if (!l.live) { l.source = ""; l.mod = ""; l.arg = "" } }
        }
    }

    // the panel's area below the bar; content is clipped to the shape as it grows
    Item {
        id: box
        visible: d.active
        x: d.drawn.x
        y: d.base.barH
        width: d.drawn.w
        height: Math.max(0, d.drawn.h)
        clip: true
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: {} }   // clicks on empty panel space stay in it
        FocusScope {
            id: scope
            anchors.fill: parent
            focus: d.open
            Keys.onEscapePressed: Ui.close()
            Slot { id: la }
            Slot { id: lb }
        }
    }
}
