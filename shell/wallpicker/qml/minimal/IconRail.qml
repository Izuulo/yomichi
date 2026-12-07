pragma ComponentBehavior: Bound
import QtQuick
import "MinimalLogic.js" as L

// Vertical frosted rail. Emits triggered(id, kind); the scene decides what each id does.
Rectangle {
  id: rail

  property var colors
  property var railCfg: ({})
  property string activeId: ""
  property var onIds: []            // ids drawn in "on" state (e.g. random running)
  property var iconOverrides: ({})  // id -> icon (e.g. lightDark sun/moon)
  signal triggered(string id, string kind)

  readonly property var items: L.railItems(railCfg)

  width: 64
  height: col.implicitHeight + 20
  radius: colors ? colors.radiusPanel : 18
  color: colors ? colors.alpha(colors.surfaceContainer, 0.78) : "#c8201f21"
  border.width: 1
  border.color: colors ? colors.alpha(colors.outline, 0.25) : "#40777777"

  Column {
    id: col
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.top: parent.top
    anchors.topMargin: 10
    spacing: 6

    Repeater {
      model: rail.items
      delegate: Loader {
        id: slot
        required property var modelData
        sourceComponent: modelData.kind === "spacer" ? spacerC : buttonC

        Component {
          id: spacerC
          Item {
            width: 44; height: 21
            Rectangle {
              anchors.centerIn: parent
              width: 24; height: 1
              color: rail.colors ? rail.colors.alpha(rail.colors.outline, 0.35) : "#555"
            }
          }
        }
        Component {
          id: buttonC
          RailButton {
            colors: rail.colors
            icon: rail.iconOverrides[slot.modelData.id] || slot.modelData.icon
            label: slot.modelData.label
            active: rail.activeId === slot.modelData.id
            on: rail.onIds.indexOf(slot.modelData.id) !== -1
            onClicked: rail.triggered(slot.modelData.id, slot.modelData.kind)
          }
        }
      }
    }
  }
}
