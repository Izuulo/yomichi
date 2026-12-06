# Party

A Pokémon team in Spotlight that levels up from your GitHub contributions. Type `:` for the team, `:pikachu` or `:25`
for the Pokédex, `:fire` for a type (your team first, then the Pokédex), or "party" to open the face (Team / Box /
Pokédex). The menubar can show the leader (`party` pill module, off by default; turn it on in bar settings).

While `:` is typed the search bar grows: on the left our pixel trainer walks the current route with the leader behind,
under a sky that follows the clock (faster on days with contributions: up to 2x at 10); on the right a menu opens the
face's tabs (click, or Ctrl+1…5; Map and Battle are greyed until the idle game has them) above the wallet and route.

Ideas from pocket-dots' `poke-team` (github.com/diegoMalagrida/pocket-dots, GPL-3.0). No code was copied; this is
our own code and style.

## First run
1. Download the Pokémon data (names, types, evolutions, animated sprites; ~60 MB, a few minutes, resumable):
   `node plugins/party/scripts/party-fetch.mjs` (`--max 151` to try it with fewer). The face offers the same with
   Enter when the data is missing.
2. `gh` must be logged in: experience comes from `gh api graphql` (the contribution calendar).
3. Open the face ("party"), pick your first Pokémon from the Pokédex.

Counting starts the day you pick it (no backlog). Each sync re-reads the calendar since then and hands out only the
difference, so offline days aren't lost and repeated syncs don't count twice. Syncs run 10 s after Spotlight starts,
every 15 min, and when the face opens (R syncs now).

## Keys (in the face)
| key | Team | Box | Pokédex |
|---|---|---|---|
| ← → ↑ ↓ | move between cards | move between cards | ↑ ↓ the list |
| Enter | evolution choices when one waits | bring back to the team | join (team, or box when full) |
| Shift+← / → | move the card (slot 1 is the leader) | | |
| L | make leader | | |
| N | nickname (empty clears it) | same | |
| B | send to the box (not the last one) | | |
| X | Exp. Share on/off | | |
| R | sync now | sync now | |
| Ctrl+Tab / Ctrl+Shift+Tab | next / previous tab | | |
| Esc | closes the chooser or nickname first, then back to the search | | |

In Spotlight, Ctrl+Enter on a Pokédex row adds that Pokémon straight away.

## Pace
All rules are pure functions in `party.js`, tuned with `PACE`:

| key | value | meaning |
|---|---|---|
| `xpPer` | 10 | XP per contribution |
| `full` | 20 | a day's first 20 contributions count in full, the rest by square root |
| `streakStep` / `streakCap` | 0.1 / 1.5 | +10 % per day in a row, at most ×1.5 |
| `leaderShare` | 0.6 | the leader takes 60 %, the others split the rest (Exp. Share: equal) |
| `costBase` / `costStep` | 300 / 5 | level n → n+1 costs 300 + 5n |
| `joinLevel` / `maxLevel` | 5 / 100 | |
| `shinyOdds` | 64 | 1 in 64, kept through evolution |
| `teamSize` / `nickMax` | 6 / 12 | |

Natures change learning speed (Speed natures 1.1, Attack / Sp. Atk 1.05, Defense / Sp. Def 0.95). Branching
evolutions wait for your choice; levels still go up meanwhile. Badges come from total contributions, the rank from
the team's total level.

## Files
- Save: `~/.local/state/yoru/party.json` (`$PARTY_STATE`), written atomically. A daily copy goes to
  `party-backups/` next to it (last 7). A broken save is kept as `party.json.broken-<time>` and the newest backup is
  restored, with a notification. A save from a newer version opens read-only.
- Data: `~/.cache/yoru/pokemon/` (`$PARTY_CACHE`): `dex.json`, `sprites/<id>.gif` (or `.png`), `shiny/<id>.gif`
  (fetched when a shiny joins or evolves).

| file | what |
|---|---|
| `party.js` | game rules, save format, contribution query (no I/O) |
| `dex.js` | Pokédex lookups and type colours |
| `Provider.qml` | owns the state: load, sync, save, backups, search results |
| `Face.qml` | the Team / Box / Pokédex face |
| `Preview.qml` | the preview for Pokédex and member rows |
| `Bar.qml`, `Scene.qml`, `Menu.qml`, `trainer.js` | the `:` bar: the walking scene (Canvas; our own 16x24 trainer) and the menu |
| `MemberCard.qml`, `DexList.qml`, `PokeSprite.qml`, `TypePills.qml` | pieces of the face (`PokeSprite`, because QtQuick has its own `Sprite`) |
| `scripts/party-fetch.mjs`, `scripts/fetchlib.mjs` | the PokéAPI download |

## Testing
- `node --test plugins/party/tests/` (rules, save, fetch helpers).
- Try it on a scratch save with a dev daemon: `PARTY_STATE=/tmp/x/party.json SPOTLIGHT_NOFOCUS=1 scripts/start.sh`.
  Put the normal daemon back afterwards.
- IPC without opening anything: `qs -c spotlight ipc call party status|dump|sync|start <id>`.
- With the face open: `qs -c spotlight ipc call partyface key Return` (or `shift+Left`, `n`, …) and
  `partyface submit <text>` press keys and submit bar text; both return the face's state as JSON.
