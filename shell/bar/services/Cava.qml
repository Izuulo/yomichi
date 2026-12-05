// The visualizer: cava's raw output (32 bars, 0..16), only while Spotify is playing, like waybar's custom/cava.
// cava runs only while it's needed (Spotify playing and the module shown).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

Singleton {
    id: root
    property bool wanted: false   // set by the pill while it's on a bar
    readonly property bool spotifyPlaying: Mpris.players.values.some(p => p.identity === "Spotify" && p.isPlaying)
    readonly property bool active: wanted && spotifyPlaying
    property var bars: []
    readonly property string conf: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/menubar-cava.conf"

    Process {
        id: cava
        running: root.active
        command: ["sh", "-c", "cat > \"$1\" <<'CFG'\n[general]\nframerate = 60\nbars = 32\nsleep_timer = 2\n[input]\nmethod = pipewire\n[output]\nmethod = raw\nraw_target = /dev/stdout\ndata_format = ascii\nascii_max_range = 16\nbar_delimiter = 59\nframe_delimiter = 10\n[smoothing]\nmonstercat = 1\nnoise_reduction = 55\nCFG\nexec cava -p \"$1\"", "sh", root.conf]
        stdout: SplitParser {
            onRead: line => { root.bars = line.split(";").filter(x => x !== "").map(Number) }
        }
        onRunningChanged: if (!running) root.bars = []
    }
}
