// Glyph + text field. All keyboard handling lives here (faces get focus while open; Esc returns).
import QtQuick

Item {
    id: bar
    required property var sp
    required property var api
    readonly property var c: api.colors
    readonly property var faceManifest: sp.face ? sp.manifestOf(sp.face) : null

    Text {
        id: glyph
        x: 20
        anchors.verticalCenter: parent.verticalCenter
        text: String.fromCodePoint(bar.faceManifest ? 0xF004D : 0xF0349)   // arrow-left : magnify
        font.family: bar.api.font
        font.pixelSize: 22
        color: bar.c.on_surface_variant
        MouseArea { anchors.fill: parent; enabled: !!bar.faceManifest; cursorShape: Qt.PointingHandCursor; onClicked: bar.sp.closeFace() }
    }

    TextInput {
        id: input
        anchors { left: glyph.right; leftMargin: 14; right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
        font.family: bar.api.font
        font.pixelSize: 22
        color: bar.c.on_surface
        selectionColor: bar.c.primary
        selectedTextColor: bar.c.on_primary
        readOnly: !!bar.faceManifest
        focus: true
        clip: true
        onTextEdited: bar.sp.text = text

        Text {
            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            visible: !input.text || !!bar.faceManifest
            text: bar.faceManifest ? bar.faceManifest.faceTitle : "Spotlight Search"
            font: input.font
            color: Qt.alpha(bar.c.on_surface_variant, 0.6)
        }

        Keys.onPressed: event => {
            const ctrl = event.modifiers & Qt.ControlModifier
            if (event.key === Qt.Key_Escape) {
                if (bar.sp.face) bar.sp.closeFace(); else bar.sp.hide()
            } else if (event.key === Qt.Key_Down || (ctrl && event.key === Qt.Key_N)) {
                bar.sp.move(1)
            } else if (event.key === Qt.Key_Up || (ctrl && event.key === Qt.Key_P)) {
                bar.sp.move(-1)
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                bar.sp.activate(undefined, { ctrl: !!ctrl })   // flushes a pending rebuild, then runs the selected item
            } else return
            event.accepted = true
        }
    }

    Connections {
        target: bar.sp
        function onTextChanged() { if (input.text !== bar.sp.text) input.text = bar.sp.text }
        function onOpenChanged() { if (bar.sp.open) input.forceActiveFocus() }
        function onFaceChanged() { if (!bar.sp.face) input.forceActiveFocus() }
    }
}
