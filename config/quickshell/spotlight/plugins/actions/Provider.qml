// Desktop commands (the same ones the keybinds run). ">" lists them all.
// `delay` waits for the panel to fade out first (screenshots and the colour picker must not catch it).
import QtQuick
import "../../core"
import "../../lib/match.js" as Match

ProviderBase {
    id: acts
    readonly property string scripts: api.home + "/.config/hypr/scripts/"
    readonly property var all: [
        { key: "lock", title: "Lock Screen", words: "lock", glyph: 0xF033E, argv: [scripts + "lock.sh"] },
        { key: "suspend", title: "Suspend", words: "sleep", glyph: 0xF0904, argv: ["systemctl", "suspend"] },
        { key: "theme", title: "Toggle Theme", words: "mono wallpaper colours colors dark", glyph: 0xF03D8,
          argv: [api.home + "/.local/bin/theme-mode", "toggle"] },
        { key: "wall-random", title: "Random Wallpaper", words: "wallpaper background", glyph: 0xF0E09,
          argv: [scripts + "wallpaper.sh", "--random"] },
        { key: "wall-picker", title: "Wallpaper Picker", words: "wallpaper background skwd", glyph: 0xF0E09,
          argv: ["skwd", "wall", "toggle"] },
        { key: "waybar", title: "Restart Waybar", words: "bar reload", glyph: 0xF0450,
          argv: ["sh", "-c", "pkill waybar; exec waybar"] },
        { key: "picker", title: "Colour Picker", words: "color pick hyprpicker", glyph: 0xF0266,
          argv: ["hyprpicker", "-a"], delay: true },
        { key: "shot", title: "Screenshot Region", words: "screenshot capture", glyph: 0xF0100,
          argv: [scripts + "screenshot.sh", "region"], delay: true }
    ]
    function search(term, prefixed) {
        const out = []
        for (let i = 0; i < all.length; i++) {
            const a = all[i]
            // empty term: keep the list order (the panel caps a section at 5, so the first ones win)
            const s = term ? Match.best(term, [a.title, a.words]) : 0.5 - i * 0.001
            if (s <= 0) continue
            out.push({ id: "action:" + a.key, key: a.key, title: a.title, subtitle: "Action",
                       glyph: String.fromCodePoint(a.glyph), score: s })
        }
        publish(term, out)
    }
    function activate(item) {
        const a = all.find(x => x.key === item.key)
        if (!a) return
        api.run(a.delay ? ["sh", "-c", 'sleep 0.25; exec "$@"', "sh"].concat(a.argv) : a.argv)
    }
}
