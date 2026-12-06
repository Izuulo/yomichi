# Party

A Pokémon team in Spotlight that levels up from your GitHub contributions. Type `:` for the team, `:pikachu` or `:25`
for the Pokédex, `:fire` for a type (your team first, then the Pokédex), or "party" to open the face (Team / Box /
Bag / Dex / Map / Battle / Log / Saves). The menubar can show the leader (`party` pill module, off by default; turn it on in bar settings).

While `:` is typed the search bar grows: on the left our pixel trainer walks the current route with the leader behind,
under a sky that follows the clock (faster on days with contributions: up to 2x at 10); on the right a menu opens the
face's tabs (Team, Bag, Dex, Map, Battle: click, or Ctrl+1…5) above the wallet, eggs, route and badges. When the
team meets a wild Pokémon (in the last 30 min), the scene shows it once: a "!", the wild one hops in, then a ball
wobbles (caught) or it runs off. After a gym battle (in the last 30 min, since Spotlight started) the scene replays
it once: each round your Pokémon (left) and the gym's (right) clash and the loser drops, with a ✓/✗ per round,
then the badge or "lost".

## Saves: real and test
Two saves: the real one and a test one to play and break things in. The Saves tab (Ctrl+8, reachable without a
team) shows which is active and switches; so do the `>` action "Switch Party Save" and
`qs -c spotlight ipc call party slot real|test|toggle`. The face header and the `:` scene show TEST in the test save.
- The test save doesn't sync GitHub (no XP, pace 1x), has no backups, and its notifications say "Test · ".
- Cheats, test save only (rows in the Saves tab: pick one, type its argument in the bar, Enter): add money
  (`50000`), items (`candy 5`, `fire stone 2`), skip time (`90`, `2h`, at most 24 h), give a Pokémon (`eevee shiny`,
  evolved forms too), set a level (`40` for the leader, `pikachu 40`), hatch every egg. Rules in `cheats.js` (pure,
  tested); every cheat refuses outside the test save. IPC: `party act cheat:money 5000 ""`.
- Reset the test save: Enter twice. Reset the real save: type the lead's name in the bar; the save is copied to
  `party-archive/` first and only deleted if the copy worked. The archives are listed in the Saves tab (real slot)
  with Restore, which archives the current real save the same way first. Archives are never pruned.
  Spec: `docs/specs/2026-12-06-party-saves-design.md`.

## The walking leader
The leader also lives on the desktop, shimeji-style: it walks on the tops of windows and along the bottom of the
screen, hops from window to window, sits now and then, rides a window that moves and falls when its window closes.
It is on the focused monitor only (it drops in from the top when focus moves) and hides behind fullscreen windows.
Window tops high enough that it would cover the menubar are not walkable. It never takes the keyboard; only its own
box takes clicks, and a click opens Spotlight at `:`.
- On/off: Super+Shift+D, the `>` action "Toggle Walking Leader", or `qs -c spotlight ipc call party leader toggle`.
  Kept in `~/.local/state/yoru/party-leader` (`on`/`off`, `$PARTY_LEADER`), not in the save. On by default.
- `Walker.qml` (a layer window, namespace `party-leader`) polls `hyprctl -j clients`/`monitors` once a second and
  after window events; the rules are in `walker.js` (pure, tested). Spec: `docs/specs/2026-12-06-party-leader-design.md`.

## The idle game
The team walks its route all the time, one minute at a time, also while Spotlight was off (up to 24 h are caught up
when it starts). Each minute has its own dice from the save's seed, so the same save always plays out the same.
Rules: `idle.js` (walking, encounters, catching, eggs), `routes.js` (8 routes, type chart), `shop.js` (prices),
`gym.js` (gyms). Spec: `docs/specs/2026-12-05-party-idle-design.md`.
- **Encounters:** chance per minute = pace / 30 (pace 1x–2x from today's contributions; a Lure doubles it). A win
  pays ₽ (level × 3) and XP; it sometimes finds an egg (1 in 40, three carried at most).
- **Catching:** the catch rule (Map tab, R) is "new species only" (the default), "everything" or "nothing". New species
  get the best ball in the bag, repeats only Poké Balls. Caught ones join the team, or the box when it's full.
- **Routes:** Meadow, Woods, Cave, Lake, Power Plant, Volcano, Old Tower, Summit. Each gym badge opens the next; with
  all eight, legendaries walk the Summit (1 in 100).
- **Gyms:** one per route, a fixed team of three. With the moves data it's one 3-v-3 battle (your lineup against
  theirs, healed at the door); without it, three level × type rounds and two wins. A win gives the badge, a loss
  closes the gym for an hour.
- **Shop (Bag tab):** balls, Rare Candy, Lures, eggs and evolution stones. Species you have seen can be bought in the
  Dex (₽ 500–10,600 by catch rate; not legendaries). Unseen species are silhouettes.
- **While you were away:** after time away, `:` starts with a summary row; Enter (or the Log tab) marks it read.

The idle game needs catch rates and base stats in `dex.json`: an older download gets a red bar at the bottom of the
face, and a click tops it up (~1,025 small requests). Battles also need learnsets and `moves.json`; the same top-up
fetches them (~2,000 more requests).

## Battles
Fights are a seeded turn-based sim (`battle.js`) once the moves data is there (`moves.json`, fetched with the
Pokédex top-up); without it the old level × type roll decides. Every member knows up to four moves from its real
learnset (`moves.js`) and learns new ones as it levels and evolves ("X learned Y and forgot Z" in the Log). Damage
uses the stats, types, STAB and crits; moves have PP, accuracy, priority, statuses (burn, poison, paralysis, sleep,
freeze) and stat stages. HP and PP carry over between fights (stored as shares of the maximum) and heal over time
while walking; a fainted member sits out until it's back at half. When the whole lineup is down the team rests
("Zz Resting" in the `:` scene) and doesn't fight.

- **Tactics** (Battle tab, T): the fighting order (Shift+←/→), the bench (Enter), a style per member (S), banned
  moves (↑↓ then B), and when to switch out (W: below 25 % or 50 % HP; M: on a bad type matchup).
- **Pre-match** (Enter on a gym): your lineup against the gym's team, with HP and moves. Enter fights, T tactics.
- **Match view:** W in the Battle tab watches the last gym fight; Enter (or a click) on a ▶ line in the Log watches
  that fight. Space pauses, 1/2/4 set the speed, S skips to the end, Esc closes. The logs are kept in
  `party-fights.json` next to the save (the newest 50 wild and 20 gym fights).
- Test save cheats: `heal` (everyone full) and `teach <name> <move>` (replaces the fourth move).

Spec: `docs/specs/2026-12-06-party-battles-design.md`.

## Boxes and the summary
Spec `docs/specs/2026-12-06-party-box-design.md`.
- **Boxes:** 32 boxes of 30 (6 × 5), like the games. New Pokémon join the team, or the first free box slot. With every
  box full, catching stops and eggs wait. Each box has one of 16 wallpapers (W cycles it; our own art).
- **The Box tab:** the selected Pokémon's details on the left, the box on the right with ◀ Box N ▶ above it, the team
  strip below. Enter picks a Pokémon up (a hand carries it), Enter again puts it down; dropping on a full slot swaps
  the two. The mouse does the same by dragging; holding a Pokémon over ◀ or ▶ flips the box. The team keeps at least
  one Pokémon.
- **Team tab:** drag a card to reorder (slot 1 is the leader); double-click opens the summary.
- **Summary** (S, or double-click): opens over the face, which grows to 860 × 580 meanwhile. Laid out like the games:
  info rows on the left (Pokédex No., name, type, nature, met, XP), the sprite on a platform with its name plate in
  the middle, a stat hexagon on the right (nature ▲ red, ▼ blue), the evolution line at the bottom. Tab flips the
  hexagon between the stats, IVs · EVs and the species' base stats; ← → the previous / next Pokémon. Moves come with
  milestone B.
- **Pokédex details** (Shift+Enter on a Dex row): the same page for any species, in the Dex list's order: base stats on
  the hexagon, category, catch rate (legendary / mythical), EV yield, caught / seen, its Pokédex entry, evolutions. Tab / Shift+Tab switch
  pages, ← → the previous / next Pokémon, Esc closes.

## Stats
Stats follow the games' formula: base stats (from the Pokédex), IVs, EVs, level and nature. They are shown now; the
battles use them from the next milestone (moves and battles).
- **IVs** (0–31 each) are fixed per Pokémon, rolled from the save's seed and its uid.
- **EVs** come from wins, like the games: the Pokémon that fought gets the beaten species' EV yield (the whole team with
  Exp. Share). At most 252 per stat, 510 in all.
- **Natures** raise one stat by 10 % and lower another by 10 % (five are neutral). They no longer change XP speed.
- **Met:** where, at what level and when each Pokémon joined (starter, caught, hatched, bought, joined, cheat). Pokémon
  from before save v3 have no met record.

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
Ctrl+Tab / Ctrl+Shift+Tab or Ctrl+1…8 switch tabs (Team, Box, Bag, Dex, Map, Battle, Log, Saves). Esc closes the chooser or
nickname first, then goes back to the search. The face opens on a tab with `faceWith party <tab>`.

| key | Team | Box | Dex |
|---|---|---|---|
| ← → ↑ ↓ | move between cards | move the cursor (box and team strip; past an edge flips the box) | ↑ ↓ the list |
| Ctrl+← / → | | previous / next box | |
| Enter | evolve (choices by level, or a stone in the bag) | pick up / put down (Esc drops it back) | buy a seen species (the first Pokémon is free) |
| Shift+Enter | | | details: base stats, catch rate, entry |
| S | summary | summary | |
| W | | next wallpaper for this box | |
| Shift+← / → | move the card (slot 1 is the leader) | | |
| L | make leader | | |
| N | nickname (empty clears it) | same | |
| C | Rare Candy: +1 level | same | |
| D, D again | let it go for ₽ level × 10 (the team keeps one) | same | |
| B | send to the box shown in the Box tab (not the last one) | bring back to the team | |
| X | Exp. Share on/off | | |
| R | sync now | sync now | |

| key | Bag | Map | Battle | Log |
|---|---|---|---|---|
| ↑ ↓ | pick an item | pick a route | pick a gym | scroll (PageUp/PageDown by 10) |
| Enter | buy one (Shift+Enter: five) | walk there (needs its badges) | pre-match (Enter again fights) | watch a ▶ fight |
| T | | | tactics (keys under Battles) | |
| W | | | watch the last gym fight | |
| R | | cycle the catch rule | | |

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

Branching evolutions wait for your choice; levels still go up meanwhile. Badges come from total contributions, the rank from
the team's total level.

## Files
- Active save: `party-slot` next to the save (`real` or `test`; anything else is real). Test save: `party-test.json`
  (a broken one is kept as `.broken-<time>` and starts empty, never from a real backup). Real-save archives:
  `party-archive/party-<date-time>.json`.
- Save: `~/.local/state/yoru/party.json` (`$PARTY_STATE`), written atomically. A daily copy goes to
  `party-backups/` next to it (last 7). An older save is migrated on load and the old file kept as `party.json.old-<time>`. A broken save is kept as `party.json.broken-<time>` and the newest backup is
  restored, with a notification. A save from a newer version opens read-only.
- Fight logs: `party-fights.json` next to the save (`party-test-fights.json` for the test save).
- Data: `~/.cache/yoru/pokemon/` (`$PARTY_CACHE`): `dex.json`, `moves.json`, `sprites/<id>.gif` (or `.png`), `shiny/<id>.gif`
  (fetched when a shiny joins or evolves).

| file | what |
|---|---|
| `party.js` | game rules, save format (v4), contribution query (no I/O) |
| `moves.js`, `battle.js`, `tactics.js`, `fights.js` | what a member knows and learns; the battle sim; the lineup and tactics; the fight-log file (pure, tested) |
| `box.js` | the 32 boxes: find, take, put, move with swaps, wallpapers (pure, tested) |
| `stats.js`, `dice.js` | natures, IVs, EVs and the stat formula; the seeded dice (pure, tested) |
| `BoxTab.qml`, `BoxSlot.qml`, `Wallpaper.qml`, `HandCursor.qml` | the Box tab: details, box grid, team strip, drag and drop |
| `Summary.qml`, `HexChart.qml` | the summary page over the face; its stat hexagon |
| `cheats.js` | the test save's cheats (pure, tested) |
| `SavesTab.qml` | the Saves tab: switch, reset, archives, cheats |
| `dex.js` | Pokédex lookups and type colours |
| `Provider.qml` | owns the state: load, sync, save, backups, search results |
| `idle.js`, `routes.js`, `shop.js`, `gym.js` | the idle game's rules (pure, tested) |
| `Face.qml` | the face: tabs, keys, the Team grid, the summary layer |
| `BagTab.qml`, `MapTab.qml`, `BattleTab.qml`, `LogTab.qml` | the other tabs |
| `TacticsView.qml`, `PreMatch.qml`, `Match.qml` | the Battle tab's tactics and pre-match screens; the match view |
| `HpBar.qml`, `MoveRow.qml` | an HP bar with a status chip; a move with type, power and PP |
| `Preview.qml` | the preview for Pokédex and member rows |
| `Bar.qml`, `Scene.qml`, `Menu.qml`, `trainer.js` | the `:` bar: the walking scene (Canvas; our own 16x24 trainer), the gym replay and the menu |
| `Walker.qml`, `walker.js` | the leader walking on the desktop |
| `MemberCard.qml`, `DexList.qml`, `PokeSprite.qml`, `TypePills.qml` | pieces of the face (`PokeSprite`, because QtQuick has its own `Sprite`) |
| `scripts/party-fetch.mjs`, `scripts/fetchlib.mjs` | the PokéAPI download |

## Testing
- `node --test plugins/party/tests/` (rules, save, fetch helpers).
- Try it on a scratch save with a dev daemon: `PARTY_STATE=/tmp/x/party.json SPOTLIGHT_NOFOCUS=1 scripts/start.sh`.
  Put the normal daemon back afterwards.
- IPC without opening anything: `qs -c spotlight ipc call party status|dump|sync|start <id>|tick|journal <n>|fight [id]`,
  `party slot ""|real|test|toggle`, `party reset test`,
  `party leader on|off|toggle|dump` (the walker's state, monitor and platforms) and
  `party act <fn> <a> <b>` (the face's actions: `buy poke 5`, `route woods ""`, `battle meadow ""`, `candy <uid> ""`, `move <uid> '{"where":"box","box":2,"slot":0}'`,
  `move <uid> '{"where":"team","index":0}'`, `wall <box> <0–15>`, `toBox <uid> <box>` …).
- To see a long time away, move `lastTick` back in a scratch save and restart the dev daemon.
- With the face open: `qs -c spotlight ipc call partyface key Return` (or `shift+Left`, `n`, …) and
  `partyface submit <text>` press keys and submit bar text; both return the face's state as JSON.
