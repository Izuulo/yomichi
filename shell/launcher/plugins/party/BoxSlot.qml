// One slot of the Box tab: a box slot (the sprite stands straight on the wallpaper, nothing else) or a team-strip
// slot (sprite + "Lv n" + a thin HP bar, dashed when empty, the leader marked, greyed while fainted). The cursor slot gets a soft highlight. Press and
// drag hands the Pokémon to the BoxTab, which draws it under the hand and decides the drop.
import QtQuick
import QtQuick.Shapes

Item {
    id: slot
    property var owner: null                     // the BoxTab
    property string area: "box"                  // "box" or "team"
    required property int index                 // the slot, from the Repeater
    property var member: null
    readonly property bool team: area === "team"
    readonly property var c: owner ? owner.c : ({})
    readonly property bool under: !!owner && owner.area === area && owner.slot === index
    readonly property bool lifted: !!member && !!owner && owner.carrying === member.uid

    // the soft highlight behind the cursor
    Rectangle {
        anchors { fill: parent; margins: slot.team ? 3 : 4 }
        radius: 12
        visible: slot.under
        color: Qt.alpha(slot.team ? (slot.c.primary || "#aec9eb") : "#ffffff", slot.team ? 0.2 : 0.22)
        border.width: 1.5
        border.color: Qt.alpha(slot.team ? (slot.c.primary || "#aec9eb") : "#ffffff", 0.45)
    }
    // team strip: an empty slot is a dashed outline, a full one a rounded well
    Rectangle {
        anchors { fill: parent; margins: 3 }
        visible: slot.team && !!slot.member && !slot.under
        radius: 12
        color: Qt.alpha(slot.c.surface_container_high || "#272a2f", 0.75)
    }
    Shape {
        anchors { fill: parent; margins: 3 }
        visible: slot.team && !slot.member
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Qt.alpha(slot.c.outline || "#8d9199", 0.5)
            strokeWidth: 1
            strokeStyle: ShapePath.DashLine
            dashPattern: [4, 3]
            fillColor: "transparent"
            PathRectangle { x: 0.5; y: 0.5; width: slot.width - 7; height: slot.height - 7; radius: 11 }
        }
    }
    // the leader's mark
    Rectangle {
        visible: slot.team && slot.index === 0
        x: 9; y: 9
        width: 7; height: 7; radius: 3.5
        color: slot.c.primary || "#aec9eb"
    }

    PokeSprite {
        id: sprite
        width: slot.team ? 40 : 44; height: width
        anchors.horizontalCenter: parent.horizontalCenter
        y: slot.team ? 4 : (parent.height - height) / 2
        visible: !!slot.member
        opacity: slot.lifted ? 0.3 : slot.member && slot.member.fainted ? 0.45 : 1
        cache: slot.owner ? slot.owner.cache : ""
        species: slot.member ? slot.member.species : 0
        shiny: !!(slot.member && slot.member.shiny)
        playing: slot.under && !slot.lifted
        glyphColor: slot.c.on_surface_variant || "#888888"
        glyphFont: slot.owner && slot.owner.api ? slot.owner.api.monoFont : glyphFont
    }
    Text {
        visible: slot.team && !!slot.member
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 6 }
        text: slot.member ? "Lv " + slot.member.level : ""
        font.family: slot.owner ? slot.owner.font : ""
        font.pixelSize: 10
        color: slot.c.on_surface_variant || "#c3c6cf"
        opacity: slot.lifted ? 0.3 : 1
    }
    HpBar {
        visible: slot.team && !!slot.member
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 2 }
        share: shareOf(slot.member)
        fainted: !!(slot.member && slot.member.fainted)
        barWidth: 30
        barHeight: 2
        chip: false
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: slot.member ? Qt.PointingHandCursor : Qt.ArrowCursor
        property point start
        property bool dragging: false
        property bool dropped: false             // this press became a drag: its release is not a click
        onPressed: mouse => { start = Qt.point(mouse.x, mouse.y); dragging = false; dropped = false }
        onPositionChanged: mouse => {
            if (!pressed || !slot.owner) return
            const p = mapToItem(slot.owner, mouse.x, mouse.y)
            if (!dragging && slot.member && Math.abs(mouse.x - start.x) + Math.abs(mouse.y - start.y) > 6) {
                dragging = true
                dropped = true
                slot.owner.dragStart(slot.member.uid, slot.area, slot.index, p)
            }
            if (dragging) slot.owner.dragMove(p)
        }
        onReleased: mouse => {
            if (!dragging || !slot.owner) return
            dragging = false
            slot.owner.dragEnd(mapToItem(slot.owner, mouse.x, mouse.y))
        }
        onCanceled: if (dragging && slot.owner) { dragging = false; slot.owner.dragCancel() }
        onClicked: if (!dropped && slot.owner) slot.owner.select(slot.area, slot.index)
        onDoubleClicked: if (slot.owner && slot.member) slot.owner.summaryRequested(slot.member.uid)
    }
}
