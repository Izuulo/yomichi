// The Pokémon party's leader: its sprite and level. Click opens Spotlight at `:` (the party bar and the team).
// Reads the save Spotlight writes (~/.local/state/yomichi/party.json, $PARTY_STATE) and follows its changes;
// hidden until a party exists. Sprites come from ~/.cache/yomichi/pokemon ($PARTY_CACHE).
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.core

Pill {
    id: pill
    panel: false
    padL: 6
    readonly property string home: Quickshell.env("HOME")
    readonly property string cache: Quickshell.env("PARTY_CACHE") || home + "/.cache/yomichi/pokemon"
    property var leader: null
    shown: !!leader
    onClicked: Quickshell.execDetached(["qs", "-c", "spotlight", "ipc", "call", "spotlight", "open", ":"])

    FileView {
        path: Quickshell.env("PARTY_STATE") || pill.home + "/.local/state/yomichi/party.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { const s = JSON.parse(text()); pill.leader = s.team && s.team.length ? s.team[0] : null }
            catch (e) {}     // a half-written file: keep the last leader
        }
        onLoadFailed: pill.leader = null
    }

    // gif, else the still png, else the shiny's normal sprite, else a Poké Ball
    readonly property var sources: !leader ? [] : (leader.shiny ? [cache + "/shiny/" + leader.species + ".gif"] : [])
                                             .concat([cache + "/sprites/" + leader.species + ".gif", cache + "/sprites/" + leader.species + ".png"])
    property int tryIndex: 0
    onSourcesChanged: tryIndex = 0
    Item {
        width: 22; height: 22
        anchors.verticalCenter: parent.verticalCenter
        AnimatedImage {
            id: img
            anchors.fill: parent
            fillMode: Image.PreserveAspectFit
            smooth: false
            asynchronous: true
            source: pill.tryIndex < pill.sources.length ? "file://" + pill.sources[pill.tryIndex] : ""
            onStatusChanged: if (status === Image.Error) pill.tryIndex++
        }
        Label {
            anchors.centerIn: parent
            visible: img.status !== Image.Ready
            text: String.fromCodePoint(0xF041D)
        }
    }
    Label { text: pill.leader ? "Lv " + pill.leader.level : "" }
}
