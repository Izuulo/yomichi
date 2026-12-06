// The type pills of a species ("Grass", "Poison") in the series' colours.
import QtQuick
import "dex.js" as Dex

Row {
    id: pills
    property var types: []
    property string font: ""
    property int size: 11
    spacing: 4
    Repeater {
        model: pills.types
        Rectangle {
            required property string modelData
            width: label.implicitWidth + 12
            height: label.implicitHeight + 4
            radius: height / 2
            color: Dex.typeColor(modelData)
            Text {
                id: label
                anchors.centerIn: parent
                text: modelData.charAt(0).toUpperCase() + modelData.slice(1)
                font.family: pills.font
                font.pixelSize: pills.size
                font.weight: Font.DemiBold
                color: "#ffffff"
                style: Text.Raised
                styleColor: "#40000000"
            }
        }
    }
}
