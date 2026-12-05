# Spotlight

A Spotlight-style search (Quickshell, `qs -c spotlight -d`) that results, previews and **faces** unfold out of.
Super tap / Super+Space toggles it (`~/.config/hypr/scripts/spotlight.sh`, rofi if the daemon is down).

## Usage
Type to search apps, windows, actions, files and the web at once. Start the text with a prefix to search one thing only:

| prefix | searches | Enter |
|---|---|---|
| `=` | calculator (`qalc`) | copies the answer |
| `@` | open windows | focuses the window |
| `>` | desktop actions (`>` alone lists them all) | runs it |
| `/` | files in `$HOME` | opens the file |
| `!` | the web (Brave Search), or a URL (`! github.com`) | opens the search or site in Brave |
| `?` | Lumen (if the plugin is installed) | |

## Requirements
- [Quickshell](https://quickshell.org) on Hyprland
- `qalc` (libqalculate) for the calculator
- `plocate`, with `scripts/index-home.sh` building `~/.cache/spotlight/home.db` (run by `spotlight-index.timer`)
- `wl-copy` (wl-clipboard) for copying results
- `brave` for web searches
- the actions plugin runs scripts from `~/.config/hypr/scripts/`, so edit `plugins/actions/Provider.qml` to match your setup
- for the tests: `node`, `jq`

## Install
Quickshell looks for configs in `~/.config/quickshell/<name>`, so clone this anywhere and symlink it there:
```
git clone https://github.com/Izuulo/spotlight ~/Documents/projects/spotlight
ln -s ~/Documents/projects/spotlight ~/.config/quickshell/spotlight
scripts/start.sh   # the daemon; Hyprland autostarts it
```
The Lumen plugin (`plugins/lumen`) comes from [lumen-search](https://github.com/Izuulo/lumen-search) and is not in this repo:
`ln -s ~/Documents/projects/localsearch/integrations/spotlight/lumen plugins/lumen`.

## Adding a plugin
Make a folder `plugins/<id>/`. The daemon picks it up on its next start (`qs kill -c spotlight; qs -c spotlight -d -n`).

`plugin.json`:
| field | default | meaning |
|---|---|---|
| `id` | required | `[a-z][a-z0-9-]*`, the folder's name |
| `name` | id | shown name |
| `section` | name | header above this plugin's results |
| `prefix` | none | one character that sends the query to this plugin only (taken: `= @ / > ! ?`) |
| `keywords` | [] | for faces: typing one offers "Open <faceTitle>" |
| `order` | 50 | section order (apps 10, panels 15, calc 20, windows 25, actions 30, files 40, web 99) |
| `weight` | 1 | multiplies scores (Top Hit competition) |
| `provider` | true | has `Provider.qml` |
| `preview` | false | has `Preview.qml` |
| `face` | false | has `Face.qml` |
| `icon` / `glyph` / `faceTitle` | | for the face's result row and bar placeholder |
| `hint` | none | grey text shown after the bare prefix (`! Search or enter a URL`) |

`Provider.qml`:
```qml
import QtQuick
import "../../core"
import "../../lib/match.js" as Match

ProviderBase {
    function search(term, prefixed) {          // term is never "" unless prefixed
        publish(term, [{ id: "mine:1", title: "Hello", subtitle: "demo", icon: "dialog-information",
                         score: Match.score(term, "hello") }])
    }
    function activate(item) { api.run(["notify-send", item.title]) }
}
```
Result fields: `id` (unique), `title`, `score` 0..1, plus optionally `subtitle`, `icon` (icon name or absolute path), `glyph`
(Nerd Font text), `detail` (default preview), `noTop`, `face` (opening it unfolds that face), `keepOpen`, and anything your
`activate` needs. For commands, use `core/LatestJob.qml`: `job.request(term, argv)` → `onResult: (term, output) => publish(term, ...)`.

`Preview.qml`: an Item with `property var entry` and `property var api`.
`Face.qml`: an Item/FocusScope with `property var api`; set `implicitWidth` (≥ 680) and `implicitHeight`. Esc folds it back.
`activate(item, mods)` gets `{ ctrl }`, and an item with `face` plus `faceArg` opens that face with the face's `arg` property set; Ctrl+Enter on it calls `activate` instead.
Open it from a keybind with `qs -c spotlight ipc call spotlight face <id>`.

`api`: `home`, `colors` (matugen), `font`, `close()`, `openFace(id, arg)`, `closeFace()`, `run(argv)`, `copy(text)`,
`hypr(lua)`, `usageBoost(key)`, `bumpUsage(key)`, `icon(name)`.

**Icons:** an `Image` whose source is `api.icon(...)` (an `image://icon/` URL) must NOT set
`asynchronous: true`. The icon provider builds a QPixmap, and doing that off the GUI thread aborts the
whole daemon (`__cxa_pure_virtual` in `QPixmap::load`). Async is fine for `file://` images.

## Testing
- `node --test tests/`: the lib/ unit tests
- `SPOTLIGHT_NOFOCUS=1 qs -c spotlight -d -n`, then `tests/ipc-check.sh "<text>" '<jq>'` and `tests/shot.sh "<text>" <name>`
