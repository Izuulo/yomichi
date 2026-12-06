# Tankobon plugin

Your [Tankobon](https://github.com/Izuulo/tankobon) library in Spotlight.

| typed | shows | Enter | Ctrl+Enter |
|---|---|---|---|
| `frieren` (no prefix) | up to 3 library matches, never the Top Hit | open the show page | the panel on it |
| `~frieren` | up to 8 matches, then "Search MyAnimeList for …" | open the show page | the panel on it |
| `~frieren s2e3` · `~berserk ch 27` · `~vol 3` | that episode or chapter first | play / read it | the panel on the show |
| `~` | opens the panel (below); backspacing to `~` lists Continue Watching, then Continue Reading | resume | the panel on it |
| `~mal frieren` · `~mal manga berserk` | MyAnimeList results ("In library" when you have it) | open the MAL page in Tankobon | open myanimelist.net |
| `~>` · `~> sync` | Tankobon's commands: Sync now, Check for updates, pages, Settings sections | run / open it | |

Shows that only the server holds say "On server". The preview shows the cover, progress, what's next, the MAL score
and your status, the airing countdown, genres and the synopsis.

## The panel (`Face.qml`)
A big face (~1100 × 640): the library on the left (Continue · Anime · Manga · Folders · Calendar, Ctrl+1…5,
shown as Tankobon's text tabs). Folders lists Tankobon's library folders, each holding its anime and manga (Enter opens one,
Esc/Backspace goes back); Anime and Manga list every show, filed or not; Continue shows 5 anime, then 5 manga, under headers. Finished shows are faded with a green tick. The selected show is on the right: hero art, facts and actions,
then a seasons bar over episode thumbnails (anime) or Tankobon's volume page (manga: read volumes folded into one row,
then each volume's cover beside its chapters in 3 columns). The keyboard stays in the bar: typing searches everything
(Go to · Library · Commands · MyAnimeList), and filter words (`tv movie ova ona special manga novel oneshot completed
watching unstarted airing finished upcoming`) filter the whole library, the other words matching titles. Keys: ↑/↓ move,
Tab list ⇄ show, ←/→ the tabs (in the list; while typing they move the cursor) or seasons and chapters (on the show), Enter plays/reads (on the folded row: unfolds it), Ctrl+Enter the show page,
Ctrl+O the folder, Ctrl+G Get… (Tankobon's Get sheet; nothing downloads from Spotlight), Ctrl+M MyAnimeList. Open it
with `~` (typed into an empty bar), Ctrl+Enter on a show, "tankobon" in the plain search, or
`qs -c spotlight ipc call spotlight faceWith tankobon anime:<id>`. Seasons, volumes, tabs and the calendar need Tankobon
M209 (`contents`, `library`, `calendar`, `detail`); folders, episode thumbnails and the format/status filters need M210
(`folders`, `thumb`, `format`, `status`). Without them the panel lists every show and leaves those out.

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
- `panel.js`: the panel's logic (tabs, folders, rows, chips, keywords, seasons, the volume layout, search sections), no Qt; `Face.qml` draws it.
- `Preview.qml`, `open.sh`.

## Testing
- `node --test shell/launcher/plugins/tankobon/tests/`
- Live, without Tankobon: start a test daemon through Hyprland (a daemon started from a script's shell dies with it),
  answering from the fixtures:
  `hyprctl dispatch "hl.dsp.exec_cmd('env SPOTLIGHT_NOFOCUS=1 TANKOBON_QUERY=$PWD/shell/launcher/plugins/tankobon/tests/fake-query.sh $PWD/shell/launcher/scripts/start.sh')"`,
  then `qs -c spotlight ipc call spotlight setText "~frieren s2e3"` and `dump`. Afterwards, put the normal one back:
  `qs kill -c spotlight; shell/launcher/scripts/start.sh`.
