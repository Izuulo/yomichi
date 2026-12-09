// The Spotlight shape. The search bar is always there; results + preview, or a face, unfold below it.
import QtQuick

Rectangle {
    id: panel
    required property var sp
    required property var api
    property bool onSpotlightScreen: true   // only this monitor's panel loads the open face
    readonly property var c: api.colors
    readonly property bool faceOpen: sp.face !== ""
    readonly property bool hasResults: !faceOpen && !sp.guide && sp.view.items.length > 0   // the guide replaces results
    readonly property bool showPreview: hasResults && sp.selectedItem !== null
    // A plugin's Bar.qml (BarHost) can widen the bar on both sides of the text field and make it taller.
    property int leftInset: barHost.leftW
    property int rightInset: barHost.rightW
    Behavior on leftInset { NumberAnimation { duration: 180; easing.type: Easing.OutQuart } }
    Behavior on rightInset { NumberAnimation { duration: 180; easing.type: Easing.OutQuart } }
    property int barH: Math.max(56, barHost.wantH)
    Behavior on barH { NumberAnimation { duration: 180; easing.type: Easing.OutQuart } }
    readonly property int listW: 680
    readonly property int previewW: 380
    readonly property int previewMinH: 240   // the preview content is ~190px tall; short lists must not squash it
    readonly property int bodyH: faceOpen ? faceHost.implicitHeight
                               : hasResults ? Math.min(Math.max(results.rowsHeight, showPreview ? previewMinH : 0), 440) : 0

    width: Math.max(faceOpen ? Math.max(listW, faceHost.implicitWidth) : showPreview ? listW + previewW : listW,
                    listW + leftInset + rightInset)
    // A plugin's Dock.qml (DockHost) can add a strip at the foot while no face is open.
    readonly property int dockH: faceOpen || sp.guide ? 0 : dockHost.wantH
    height: barH + (bodyH > 0 ? bodyH + 1 : 0) + (dockH > 0 ? dockH + 1 : 0)
    Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutQuart } }
    Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutQuart } }
    radius: 18
    color: Qt.alpha(c.surface, sp.settings.appearance.panelOpacity)
    border.width: 1
    border.color: Qt.alpha(c.outline, 0.35)
    clip: true

    MouseArea { anchors.fill: parent }   // clicks on the panel must not reach the close-on-click-outside area

    BarHost { id: barHost; sp: panel.sp; api: panel.api; active: panel.onSpotlightScreen; x: 0; y: 0; width: panel.width; height: panel.barH }
    SearchBar {
        id: bar; sp: panel.sp; api: panel.api; x: 0; y: 0; width: panel.width; height: panel.barH
        leftInset: panel.leftInset; rightInset: panel.rightInset; plugBar: barHost.item
    }

    Rectangle {
        y: panel.barH; width: panel.width; height: 1
        visible: panel.height > panel.barH + 1
        color: Qt.alpha(panel.c.outline, 0.25)
    }

    ResultList {
        id: results
        sp: panel.sp; api: panel.api
        x: 0; y: panel.barH + 1
        width: panel.showPreview ? panel.width - panel.previewW : panel.width
        height: Math.max(0, panel.height - panel.barH - 1 - (panel.dockH > 0 ? panel.dockH + 1 : 0))
        visible: !panel.faceOpen && !panel.sp.guide
    }

    PreviewPane {
        sp: panel.sp; api: panel.api
        x: panel.width - panel.previewW; y: panel.barH + 1
        width: panel.previewW
        height: Math.max(0, panel.height - panel.barH - 1 - (panel.dockH > 0 ? panel.dockH + 1 : 0))
        visible: panel.showPreview
    }

    Rectangle {
        y: panel.height - panel.dockH - 1; width: panel.width; height: 1
        visible: panel.dockH > 0 && panel.height > panel.barH + panel.dockH + 1
        color: Qt.alpha(panel.c.outline, 0.25)
    }
    DockHost {
        id: dockHost
        sp: panel.sp; api: panel.api
        active: panel.onSpotlightScreen
        x: 0; y: panel.height - panel.dockH
        width: panel.width
        visible: panel.dockH > 0
    }

    FaceHost {
        id: faceHost
        sp: panel.sp; api: panel.api
        active: panel.onSpotlightScreen
        x: 0; y: panel.barH + 1
        width: panel.width
        height: implicitHeight
        visible: panel.faceOpen
    }
}
