// The one-row views put a RowWheel over a horizontal ListView: sideways wheel events
// must reach it (a WheelHandler inside the ListView never sees them).
import QtQuick
import QtTest
import "../../qml/minimal"
Item {
  id: root; width: 800; height: 300
  property int hits: 0
  Item { id: content; anchors.fill: parent; layer.enabled: true
    ListView { id: strip; anchors.fill: parent; orientation: ListView.Horizontal; interactive: false
      model: 20; spacing: 10; leftMargin: 300; rightMargin: 300
      delegate: Item { width: 200; height: 300; MouseArea { anchors.fill: parent; hoverEnabled: true } }
    }
  }
  RowWheel { anchors.fill: parent; z: 5; onStep: n => root.hits += Math.abs(n) }
  TestCase {
    name: "RowWheel"; when: windowShown
    function test_v() { root.hits = 0; mouseWheel(root, 400, 150, 0, -120); compare(root.hits, 1, "vertical over a card") }
    function test_h() { root.hits = 0; mouseWheel(root, 400, 150, -120, 0); compare(root.hits, 1, "horizontal over a card") }
    function test_margin() { root.hits = 0; mouseWheel(root, 50, 150, 0, -120); compare(root.hits, 1, "over the empty margin") }
  }
}
