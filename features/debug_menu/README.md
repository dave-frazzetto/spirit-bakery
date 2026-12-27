# Debug menu

Scene ids (`SceneRouter.SCENES`): `debug_menu`.
Rules for every feature are in [CLAUDE.md](../../CLAUDE.md), the shared loop in [docs/game-loop.md](../../docs/game-loop.md).

## Overview

- Debug menu (ADR `debug-menu-in-the-main-menu`, PRD `bakery-day-loop` FR-11; also reached in game from the
  `GameMenu`'s Debug button, as an overlay over the paused scene): a `TabContainer` with one tab per area that changes
  `GameState` directly or calls `DayCycle`:

## Bakery tab

- Bakery:
  - +Obols, fill pantry, add pastries, reopen the shop today (`DayCycle.reopen_shop`: today's session can be held
    again), sleep now, clear compost, one toggle per upgrade: owned for free / removed, popularity slider and -10 /
    +10 through `Popularity`,
  - "Jump to day": a new game on the morning of day N with the stars, Obols, popularity and upgrades a good player is
    assumed to have then
    - `DayJump` in `core/debug/` over `DayProgress`, `data/balance/day_progress.tres`, the same schedule the route
      sim's `day=N` uses
    - onboarding seen from day 2, spell book tabs unlocked before day N revealed

## Dungeon tab

- Dungeon (max HP, unlock the door today, +10 bones and +1 Obi level on the live run: their offers open on resume;
  "Reset level reveal", "Reset Moonlight onboarding", "Force rarities" of the live run's next offers)

## Cards tab

- Cards (add any card of `data/cards`, remove, hex / unhex a copy for free, reset to the starting deck; during an
  expedition it edits the RUN deck, labelled "Current expedition deck", from the next fight, `GameState.deck`
  untouched)

## Combat tab

- Combat (the Combat Test, `combat_test`; "Current HP": SpinBox, Full heal, Set to 1 on the live fight's witch, 0
  loses the fight when play resumes)

## Familiars tab

- Familiars (a rank SpinBox per litable star of Obi's chart (free), +1 star, Reset Obi's stars; during a run the run's
  modifiers and max HP follow at once; PRD `familiar-constellations` FR-9)

## Live run and bottom bar

- the Dungeon tab's Max HP also updates a live run and its "Current HP" sets the run's HP while exploring (0 ends the
  run like a lost fight)
- all of it through `LiveSession` (`core/debug/`)
- a status line (day, Obols, popularity, deck, pantry, stars lit)
- bottom bar: start a fresh game at the bakery (sets `intro_seen`), skip to the first generated room (a fresh game
  straight into a dungeon run past the abyss edge, `SceneRouter.KEY_SKIP_TO_GENERATED`), end game at the bakery:
  - a fresh game with every onboarding flag set: the intro, Obi's tour, every spell book tab revealed and visited, the
    Moonlight meter revealed (`MoonlightOnboarding.FLAG`), and every save-scoped once-only story beat
  - every upgrade owned, the star cap bought and spent one rank at a time round the chart, popularity at max, 9999
    Obols, a full pantry
- go to the bakery, Delete save (two-press), Back (or Esc: where it was opened from, the main menu or the paused
  scene's game menu, exactly as it was).
- A new area adds a tab
