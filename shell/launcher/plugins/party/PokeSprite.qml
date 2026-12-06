// A Pokémon's sprite from the cache: the animated gif, else the still png, else a Poké Ball glyph.
// A shiny tries its shiny gif first (fetched when it joins) and falls back to the normal sprite meanwhile.
import QtQuick

Item {
    id: sp
    property string cache: ""
    property int species: 0
    property bool shiny: false
    property bool playing: true
    property color glyphColor: "#888888"
    property string glyphFont: "JetBrainsMono Nerd Font"
    readonly property var sources: !cache || species <= 0 ? [] : (shiny ? [cache + "/shiny/" + species + ".gif"] : []).concat(
        [cache + "/sprites/" + species + ".gif", cache + "/sprites/" + species + ".png"])
    property int tryIndex: 0
    readonly property real naturalWidth: img.status === Image.Ready ? img.implicitWidth : 0     // the gif's own size
    readonly property real naturalHeight: img.status === Image.Ready ? img.implicitHeight : 0
    onSourcesChanged: tryIndex = 0

    AnimatedImage {
        id: img
        anchors.fill: parent
        fillMode: Image.PreserveAspectFit
        smooth: false                       // pixel art stays crisp when scaled up
        asynchronous: true
        playing: sp.playing && sp.visible
        source: sp.tryIndex < sp.sources.length ? "file://" + sp.sources[sp.tryIndex] : ""
        onStatusChanged: if (status === Image.Error) sp.tryIndex++
    }
    Text {
        anchors.centerIn: parent
        visible: img.status !== Image.Ready
        text: String.fromCodePoint(0xF041D)
        font.family: sp.glyphFont
        font.pixelSize: Math.max(8, Math.min(sp.width, sp.height) * 0.45)
        color: sp.glyphColor
        opacity: 0.5
    }
}
