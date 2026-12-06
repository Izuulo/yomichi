// Glyph + text field. All keyboard handling lives here (faces get focus while open; Esc returns).
// A face can take text from the bar: while its `barHint` isn't "", the bar is editable with that hint, Enter calls
// `barSubmit(text)` (true clears the bar) and other keys go to `barKey(event)` (true when the face used the key).
// An optional `barText(text)` sees every edit, for faces that search as you type.
import QtQuick
import "core"
import "lib/keys.js" as Kb

Item {
    id: bar
    required property var sp
    required property var api
    property int leftInset: 0          // room a plugin's Bar.qml takes left and right of the field (BarHost)
    property int rightInset: 0
    property var plugBar: null         // that Bar.qml item: its barKey(event) sees keys first
    readonly property var c: api.colors
    readonly property var faceManifest: sp.face ? sp.manifestOf(sp.face) : null
    readonly property var barFace: sp.face && sp.faceItem && sp.faceItem.barHint !== undefined ? sp.faceItem : null
    readonly property string barHint: barFace ? barFace.barHint : ""
    readonly property string guideKey: {
        const l = Kb.label(sp.settings.keybinds.app.guide)
        return l === "None" ? "" : l.split("  ").join("+")
    }
    onBarHintChanged: if (barHint && sp.open) Qt.callLater(() => input.forceActiveFocus())

    Text {
        id: glyph
        x: 20 + bar.leftInset
        anchors.verticalCenter: parent.verticalCenter
        text: String.fromCodePoint(bar.faceManifest ? 0xF004D : 0xF0349)   // arrow-left : magnify
        font.family: bar.api.monoFont
        font.pixelSize: Math.round(22 * bar.api.textScale)
        color: back.containsMouse ? bar.c.on_surface : bar.c.on_surface_variant
        Press { id: back; anchors.margins: -8; enabled: !!bar.faceManifest; hoverScale: 1.15; pressScale: 0.85; onClicked: bar.sp.closeFace() }
    }

    TextInput {
        id: input
        anchors { left: glyph.right; leftMargin: 14; right: parent.right; rightMargin: 20 + bar.rightInset; verticalCenter: parent.verticalCenter }
        font.family: bar.api.font
        font.pixelSize: Math.round(22 * bar.api.textScale)
        color: bar.c.on_surface
        selectionColor: bar.c.primary
        selectedTextColor: bar.c.on_primary
        readOnly: !!bar.faceManifest && !bar.barHint
        focus: true
        clip: true
        onTextEdited: {
            if (!bar.faceManifest) bar.sp.text = text
            else if (bar.barFace && typeof bar.barFace.barText === "function") bar.barFace.barText(text)   // live search in a face
        }

        Text {
            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            visible: !input.text || (!!bar.faceManifest && !bar.barHint)
            text: bar.barHint || (bar.faceManifest ? bar.faceManifest.faceTitle : "Spotlight Search")
            font: input.font
            color: Qt.alpha(bar.c.on_surface_variant, 0.6)
        }
        // On the empty search: how to open the guide, with the key as it's bound now.
        Text {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            visible: !input.text && !bar.faceManifest && !bar.sp.guide && bar.guideKey !== ""
            text: bar.guideKey + " for the guide"
            font.family: bar.api.font
            font.pixelSize: Math.round(13 * bar.api.textScale)
            color: Qt.alpha(bar.c.on_surface_variant, 0.45)
        }
        // After a bare prefix: its hint, one space after what was typed ("! Search or enter a URL").
        Text {
            x: input.contentWidth
            anchors.verticalCenter: parent.verticalCenter
            visible: !bar.faceManifest && !!bar.sp.prefixHint
            text: (/\s$/.test(input.text) ? "" : " ") + bar.sp.prefixHint
            font: input.font
            color: Qt.alpha(bar.c.on_surface_variant, 0.6)
        }

        Keys.onPressed: event => {
            const ctrl = event.modifiers & Qt.ControlModifier
            const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter
            const app = bar.sp.settings.keybinds.app
            if (Kb.matches(app.guide, event)) { bar.sp.toggleGuide(); event.accepted = true; return }
            if (event.key === Qt.Key_Escape && bar.sp.guide) { bar.sp.guide = false; event.accepted = true; return }
            if (bar.plugBar && !bar.barFace && typeof bar.plugBar.barKey === "function" && bar.plugBar.barKey(event)) { event.accepted = true; return }
            if (bar.barFace) {
                if (enter && !ctrl && bar.barHint && input.text.trim()) {
                    if (!event.isAutoRepeat && bar.barFace.barSubmit(input.text)) input.text = ""
                    event.accepted = true
                    return
                }
                // Ctrl+C with a selection copies it as usual; everything else the face can take first.
                const copying = ctrl && event.key === Qt.Key_C && input.selectedText !== ""
                if (!copying && bar.barFace.barKey(event)) { event.accepted = true; return }
                if (enter) { event.accepted = true; return }
            }
            if (event.key === Qt.Key_Escape) {
                if (bar.sp.face) bar.sp.closeFace(); else bar.sp.hide()
            } else if (event.key === Qt.Key_Down || Kb.matches(app.next, event)) {
                bar.sp.move(1)
            } else if (event.key === Qt.Key_Up || Kb.matches(app.prev, event)) {
                bar.sp.move(-1)
            } else if (Kb.matches(app.altRun, event)) {
                bar.sp.activate(undefined, { ctrl: true })    // the "other way": e.g. a face item's own action
            } else if (enter) {
                bar.sp.activate(undefined, { ctrl: false })   // flushes a pending rebuild, then runs the selected item
            } else return
            event.accepted = true
        }
    }

    Connections {
        target: bar.sp
        function onTextChanged() {
            if (input.text === bar.sp.text) return
            input.text = bar.sp.text
            // Text set from outside (IPC setText) reaches a face that searches as you type, like typing does.
            if (bar.barFace && typeof bar.barFace.barText === "function") bar.barFace.barText(input.text)
        }
        function onOpenChanged() { if (bar.sp.open) input.forceActiveFocus() }
        function onFaceChanged() { input.text = bar.sp.text; if (!bar.sp.face) input.forceActiveFocus() }
    }
}
