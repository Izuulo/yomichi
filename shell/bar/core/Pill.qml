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
    Behavior on slotWidth { NumberAnimation { duration: 160; easing.type: Easing.OutQuart } }
    width: slotWidth
    height: implicitHeight

    Component.onCompleted: Ui.register(moduleId, screenName, pill)
    Component.onDestruction: Ui.unregister(moduleId, screenName, pill)
    function toggle() {
        const p = pill.mapToItem(null, 0, 0)
        Ui.toggle(moduleId, screenName, p.x, pill.width, panelArg)
    }

    Rectangle {
        id: bg
        anchors.fill: parent
        radius: 10
        // The dark base stays on hover/open (a light tint alone let light wallpapers wash out the white text);
        // hover and open only add a faint highlight on top of it.
        color: Qt.alpha(Config.colors.surface, 0.62)
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Config.colors.on_surface
            opacity: pill.open ? 0.10 : press.containsMouse ? 0.06 : 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
        border.width: 1
        border.color: Qt.alpha(Config.colors.primary, pill.open ? 0.9 : 0.45)
        Behavior on color { ColorAnimation { duration: 120 } }
        Behavior on border.color { ColorAnimation { duration: 120 } }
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
