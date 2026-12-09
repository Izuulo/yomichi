// One rounded pill on the bar, waybar style. Clicking opens this module's dropdown (if `panel`), or emits clicked.
// Put the pill's content inside it; the pill sizes to it. `fg` is the module's colour (waybar's per-module colour).
import QtQuick
import qs.services

Item {
    id: pill
    required property string moduleId
    required property string screenName
    property bool panel: true
    property bool shown: true        // false hides the pill and its slot (use this, not visible)
    property bool preview: false     // edit panel preview: not registered, so IPC and dropdowns keep the real pill
    property string panelArg: ""
    property color fg: Config.colors.on_surface
    property real padL: 12
    property real padR: 12
    default property alias content: row.data
    readonly property bool open: Ui.isOpen(moduleId, screenName) && (panelArg === "" || Ui.arg === panelArg)
    readonly property alias hovered: press.containsMouse
    signal clicked(var mouse)
    signal wheel(int dir)          // -1 up, +1 down
    signal rightClicked()
    signal middleClicked()

    implicitWidth: row.implicitWidth + padL + padR
    implicitHeight: 28
    // The bar's slot sizes from slotWidth, not width: its Loader writes the layout's width back into the pill,
    // which broke a `width:` binding mid-animation and froze the pill narrower than its content.
    property real slotWidth: implicitWidth
    Behavior on slotWidth { Anim { kind: "spatialFast" } }
    width: slotWidth
    height: implicitHeight

    Component.onCompleted: if (!preview) Ui.register(moduleId, screenName, pill)
    Component.onDestruction: if (!preview) Ui.unregister(moduleId, screenName, pill)
    function toggle() {
        const p = pill.mapToItem(null, 0, 0)
        Ui.toggle(moduleId, screenName, p.x, pill.width * Config.barScale, panelArg)
    }

    // strip style: flat, only a rounded tint on hover / when open. pills style: a glass chip with an outline; while its
    // panel is open the bar's glass draws pill + panel as one shape (Ui.drawn), so the chip's own background steps aside.
    readonly property bool strip: !Config.settings.bar || Config.settings.bar.style !== "pills"
    readonly property bool drawnByBar: !strip && (Ui.drawn[screenName] || "") === moduleId + "@" + screenName
    onDrawnByBarChanged: { if (drawnByBar) { showBg.stop(); bg.opacity = 0 } else showBg.restart() }
    Anim { id: showBg; target: bg; property: "opacity"; to: 1; kind: "effectsFast" }
    Rectangle {
        id: bg
        anchors.fill: parent
        radius: 10
        color: pill.strip ? "transparent" : Qt.alpha(Config.colors.surface, Config.settings.bar ? Config.settings.bar.glass : 0.82)
        border.width: pill.strip || (Config.settings.bar && !Config.settings.bar.outline) ? 0 : 1
        border.color: Qt.alpha(Config.colors.primary, 0.45)
        Behavior on color { CAnim {} }
    }
    Rectangle {
        anchors.fill: parent
        radius: 10
        color: Config.colors.on_surface
        opacity: pill.open && !pill.drawnByBar ? 0.10 : press.containsMouse ? 0.06 : 0
        Behavior on opacity { Anim { kind: "effectsFast" } }
    }
    // Under the content, so icons with their own MouseArea (tray, desktops) get their clicks first.
    MouseArea {
        id: press
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) pill.rightClicked()
            else if (mouse.button === Qt.MiddleButton) pill.middleClicked()
            else if (pill.panel) pill.toggle()
            else pill.clicked(mouse)
        }
        onWheel: ev => { if (ev.angleDelta.y !== 0) pill.wheel(ev.angleDelta.y > 0 ? -1 : 1) }
    }
    Row {
        id: row
        x: pill.padL
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
    }
}
