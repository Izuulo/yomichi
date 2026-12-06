# Tankobon plugin

Your [Tankobon](https://github.com/Izuulo/tankobon) library in Spotlight. Design:
`../../docs/superpowers/specs/2026-12-06-tankobon-design.md`.

| typed | shows | Enter | Ctrl+Enter |
|---|---|---|---|
| `frieren` (no prefix) | up to 3 library matches, never the Top Hit | open the show page | resume |
| `~frieren` | up to 8 matches, then "Search MyAnimeList for …" | open the show page | resume |
| `~frieren s2e3` · `~berserk ch 27` · `~vol 3` | that episode or chapter first | play / read it | open the show page |
| `~` | Continue Watching, then Continue Reading | resume | open the show page |
| `~mal frieren` · `~mal manga berserk` | MyAnimeList results ("In library" when you have it) | open the MAL page in Tankobon | open myanimelist.net |
| `~>` · `~> sync` | Tankobon's commands: Sync now, Check for updates, pages, Settings sections | run / open it | |

Shows that only the server holds say "On server". The preview shows the cover, progress, what's next, the MAL score
and your status, the airing countdown, genres and the synopsis.

## How it talks to Tankobon
- **`tankobon-query`** (Tankobon M208, installed to `~/.local/bin` by Tankobon's `scripts/install-linux.sh desktop`):
  read-only JSON for `search`, `continue`, `detail` and `mal`. `$TANKOBON_QUERY` points at another build.
  Without it, `~` shows an install hint and plain searches show nothing.
- **`tankobon://` links**, opened by `open.sh`: it runs `gio open` (which starts Tankobon if it isn't running; plain `xdg-open` can't on Hyprland, see the script) and then
  focuses the window, because Hyprland may refuse Tankobon's own focus request.

## Files
- `tankobon.js`: all the logic (modes, the query's argv, JSON → rows, commands, errors), no Qt.
- `Provider.qml`: runs the query (MyAnimeList after a 250 ms pause in typing), keeps each query's last rows, and
  fetches details for the preview.
- `Preview.qml`, `open.sh`.

## Testing
- `node --test shell/launcher/plugins/tankobon/tests/`
- Live, without Tankobon: start a test daemon through Hyprland (a daemon started from a script's shell dies with it),
  answering from the fixtures:
  `hyprctl dispatch "hl.dsp.exec_cmd('env SPOTLIGHT_NOFOCUS=1 TANKOBON_QUERY=$PWD/shell/launcher/plugins/tankobon/tests/fake-query.sh $PWD/shell/launcher/scripts/start.sh')"`,
  then `qs -c spotlight ipc call spotlight setText "~frieren s2e3"` and `dump`. Afterwards, put the normal one back:
  `qs kill -c spotlight; shell/launcher/scripts/start.sh`.
