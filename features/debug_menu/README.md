# Debug menu

Scene ids (`SceneRouter.SCENES`): `debug_menu`.
Rules for every feature are in [CLAUDE.md](../../CLAUDE.md), the shared loop in [docs/game-loop.md](../../docs/game-loop.md).

## Overview

- ADR `debug-menu-in-the-main-menu`, PRD `bakery-day-loop` FR-11.
- It is also reached in game from the `GameMenu`'s Debug button, as an overlay over the paused scene.
- A `TabContainer` has one tab per area, and each tab changes `GameState` directly or calls `DayCycle`.
- A new area adds a tab.
- Each tab is a `ScrollContainer`: wheel, scroll bar, or a finger dragging anywhere, also on a button. The title, the tab bar and
  the bottom bar (with Back at the right end) stay in place.
- It wears the project's UI set. `_fit_for_thumbs` makes every button and field at least `control_height` (80) high, also those
  built in code, so a new control needs no size. Use `_make_row(title)` for a row: it wraps when the screen is narrow.
- Code finds nodes by unique name (`%DungeonBox`, `%UpgradesCol`, `%CombatBox`), never by path.
- A status line shows day, Obols, popularity, deck, pantry and stars lit.
- Changes to a live run go through `LiveSession` (`core/debug/`).

## Bakery tab

- +Obols, fill pantry and add pastries.
- Reopen the shop today: `DayCycle.reopen_shop` lets today's session be held again.
- Sleep now, and clear compost.
- One toggle per upgrade: owned for free, or removed.
- A popularity slider and -10 / +10, through `Popularity`.
- "Jump to day" starts a new game on the morning of day N.
- It gives the stars, Obols, popularity and upgrades a good player is assumed to have by then.
- It is `DayJump` in `core/debug/` over `DayProgress` (`data/balance/day_progress.tres`).
- The route sim's `day=N` uses the same schedule.
- From day 2 onboarding counts as seen.
- Spell book tabs unlocked before day N are revealed.

## Dungeon tab

- Max HP, and unlock the door today.
- "New run at" forest (level 2), caves (4), sunlit depths (6) or boss room (7): a fresh game straight into a dungeon run
  in a room of that level (`SceneRouter.KEY_SKIP_TO_LEVEL`).
- On the live run: +10 bones and +1 Obi level, whose offers open on resume.
- "Reset level reveal" and "Reset Moonlight onboarding".
- "Force rarities" of the live run's next offers.
- Max HP also updates a live run.
- "Remove all enemies from this room" clears the room while exploring: no fights, no rewards, its doors open (or the
  pentagram leads home, also when the boss was never summoned).
- "Current HP" sets the run's HP while exploring; 0 ends the run like a lost fight.

## Cards tab

- The two lists scroll on their own, so the buttons under them stay near.
- Add any card of `data/cards`, and remove cards.
- Hex or unhex a copy for free.
- Reset to the starting deck.
- During an expedition it edits the RUN deck, labelled "Current expedition deck".
- That edit applies from the next fight, and `GameState.deck` is untouched.

## Combat tab

- It opens the Combat Test (`combat_test`).
- "Current HP" on the live fight's witch has a SpinBox, Full heal and Set to 1.
- A value of 0 loses the fight when play resumes.
- "Win current fight" fells every enemy (a boss's second phase and on-death effects are skipped); the victory and its
  rewards play when play resumes.

## Familiars tab

- A rank SpinBox per litable star of Obi's chart, free of charge.
- +1 star, and Reset Obi's stars.
- During a run the run's modifiers and max HP follow at once.
- PRD `familiar-constellations` FR-9.

## Bottom bar

- Start a fresh game at the bakery (sets `intro_seen`).
- Skip to the first generated room: a fresh game straight into a dungeon run past the abyss edge
  (`SceneRouter.KEY_SKIP_TO_GENERATED`).
- End game at the bakery: a fresh game with every onboarding flag set and every upgrade owned.
- "Every onboarding flag" means the intro, Obi's tour, every spell book tab revealed and visited, the Moonlight meter
  revealed (`MoonlightOnboarding.FLAG`) and every save-scoped once-only story beat.
- End game also buys the star cap and spends it one rank at a time round the chart.
- It also sets popularity to the maximum, gives 9999 Obols and fills the pantry.
- Go to the bakery.
- Delete save (two-press).
- Back, or Esc, returns where the menu was opened from: the main menu or the paused scene's game menu, exactly as it was.
