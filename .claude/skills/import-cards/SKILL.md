---
name: import-cards
description: Import player cards from a CSV or spreadsheet into data/cards/*.tres in Spirit Bakery. Use when the user gives a CSV, a spreadsheet export or a pasted table of cards (names, costs, abilities or effects) to add or update, or asks to "implement these cards". Checks every row first, then asks the user about overwrites, abilities that do not exist yet and anything ambiguous before writing.
---

# Import cards from a CSV

The importer is `addons/card_importer/` (ADR `card-csv-importer`). One node-free class, `CardCsvImporter`, does all the
checking and writing. It is used by:

- the editor window **Project > Tools > Import Cards from CSV…**, for designers without Claude;
- the command line `addons/card_importer/import_cards.gd`, which is what this skill runs.

Never hand-write card `.tres` files when this tool can do it. Never write without a dry run first.

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
IMPORT="$GODOT --headless --path . -s addons/card_importer/import_cards.gd --"
$IMPORT --catalog --json=<scratch>/catalog.json        # effect vocabulary: effects + params, kinds, rarities, targets, statuses
$IMPORT <scratch>/cards.csv --json=<scratch>/plan.json # dry run (exit 2 = some rows have problems)
$IMPORT <scratch>/cards.csv --apply --overwrite=id1,id2 --skip=id3   # write; --overwrite=all only if the user said so
```

A run ends with `CARD_IMPORT_DONE exit=<n>`. A run without that line crashed: treat it as a failure. Keep throwaway CSVs in the
scratchpad. The `.tres` files in `data/cards/` are the only source of the cards (ADR `card-lab-reads-and-writes-the-game-s-card-files-directly`): never keep a card CSV in the project. To change existing cards, write a throwaway CSV with the `id` and only the changed cells (empty cells keep the card's value) and run it with `--apply --overwrite=<ids>`. `--export=<scratch>/cards.json` lists every card with its current values. A card being designed is a real card with `active = no` (the Card Lab's New card and Duplicate make inactive cards); `tools/card_lab/design.csv` holds only each card's `id, archetype, role`.

## CSV format the tool reads

Header row, any order: `id, name, active, kind, rarity, cost, target, effects, description, rules_text, color, school, wildcard, sweep, ethereal, moon_phase, moon_phase_cost, fits_anywhere, dynamic_cost, token, hexed, hexed_of, reward, hidden` (`reward`: yes / no, whether the card is in the reward pool (`CardData.in_reward_pool`; an empty cell keeps the value, a new card is in the pool); `hidden`: yes / no, keeps the card out of the Grimoire, debug lists and rewards (the prologue cards); `active`: yes / no, right after `name` (an inactive card never reaches players: no rewards, bone shop, Grimoire or new-game decks, and its copies leave saved decks; the debug menu and the Combat Test still list it; an empty cell keeps the card's value, a new card is active); `school`: none, dreams (every player card is dreams); referencing cards by id: `add_cards(sweet_dream)`; every flag column is yes or no; `moon_phase_cost` 0..9; `sweep`: the card hits every enemy; `token = yes` writes the card to `data/cards/tokens/`; `hexed_of = <base id>` (implies `hexed = yes`) writes a hexed version to `data/cards/hexed/`, it may share its base card's name (PRD `hexed-cards`); an effects cell of `none` means no effects; a `rules_text` cell of `-` clears an existing card's explicit rules text (an empty cell keeps it); `add_cards(<card id>)` takes an existing card or one created in the same CSV). Cards target only the front enemy (`opponent_front`) or the witch (`self`): never write other enemy targets on cards, use `sweep` instead). A new card needs
`name, kind, cost, effects`. `id` is the file name and defaults to the name in snake_case. For an existing card, empty
cells keep the current value.

`effects` holds abilities separated by `;`, for example `damage(6, target=opponent_all); apply_status(sleep); draw(1, timing=afterimage)`. There is no "once" timing (ADR `no-once-effects-on-cards`): ask the user to give such an effect a Moonlight cost (`spend_moonlight(N); ...(if_paid=yes)`: paid once, when the card is played, and kept on every replay; no card adds Moonlight, PRD `new-moonlight-meter`). Any effect takes one condition: `block(1, when=block_at_least, value=5, instead=4)` ("With 5+ block, gain 4 instead"), or without `instead` the effect only happens while it holds (ADR `card-effects-carry-one-condition-with-an-optional-better-number`).
Positional values fill the effect's parameters in order; `name=value` sets one by name. The catalog is the source of
truth for names, parameters, ranges and enum values. Effects are discovered from the `CardEffect` scripts, so do not
rely on memory.

## Steps

1. **Worktree first.** Follow `.claude/rules/project.md`: work in a `slice-N-<name>` worktree, never in the main checkout.
   If the worktree is new, import it twice before the first run (see CLAUDE.md).
2. **Read the catalog** (`--catalog --json`) and the user's file.
3. **Normalise into the tool format.** Write `<scratch>/cards.csv`. Map the user's columns onto the tool's columns and
   translate free-text abilities ("Deal 5 damage to all enemies, gain 2 block") into effect syntax using only catalog
   names. Do not invent numbers. Write down every guess (a column you mapped by meaning, a wording that fits two
   effects, a missing cost or kind) as a question for step 5. If the file is already in the tool format, use it as is.
4. **Dry run** with `--json` and read the plan. Each row has a `status`:
   - `new`: will be created.
   - `unchanged`: identical to the existing card; nothing to do.
   - `update`: the card exists and the CSV changes it. `changes` lists `field: old -> new`. This is an overwrite.
   - `error`: `errors[].code` is one of `unknown_effect` (an ability the game does not have), `unknown_param`,
     `unknown_status`, `bad_value`, `missing_field`, `name_taken` (another card file already uses the name),
     `duplicate_id` or `duplicate_name` (listed twice in the CSV), or `parse_error`.
5. **Ask the user before writing.** Use AskUserQuestion, batched, at most 4 questions per call, with a recommended
   option first. Every question names the card and quotes the CSV text. Ask about:
   - **Overwrites** (`update` rows): show the diff. Options: overwrite; keep the existing card; import under a new
     name instead.
   - **Abilities that do not exist** (`unknown_effect`): describe the ability you would build (its parameters and what
     `describe()` would say). Options: implement it as a new effect; approximate it with existing effects (spell out
     the approximation); skip the card.
   - **Unknown statuses**: create a new `StatusEffect` `.tres` (or a new status script if the behaviour is new), or
     use an existing status.
   - **Name clashes and duplicates**: which row or card wins, or a rename.
   - **Translation guesses** from step 3, and values out of range (cost 0 to 9, effect parameter ranges in the catalog).
   - Optionally, whether new cards should stay out of the reward pool (`reward = no`; a new card is in it by default)
     or go into the starter deck. The importer never edits decks; do that only if asked.

   Do not apply a guessed fix silently. If a problem has one obvious fix (a typo such as `Attak`), say what you fixed in
   the final report.
6. **New abilities.** For each approved one, check ADR `effect-library-resources`. Then add one script in
   `features/combat/effects/` that extends `CardEffect`, with a `class_name` ending in `Effect`, typed `@export`
   parameters with `@export_range`, `apply(ctx)` going through `EffectContext`, and `describe()`. Give it a unit test
   on `tests/support/combat_test_kit.gd` fixtures. Refresh the class cache (`$GODOT --headless --path . --import`) and
   re-run the dry run: the new effect now appears in the catalog under its snake_case name.
7. **Apply** with `--apply`, passing `--overwrite=` only the approved ids and `--skip=` the ids the user declined.
   Check that every intended row says `created` or `updated`.
8. **Verify**: `tests/run_tests.sh -gselect=test_combat_data` (every card loads, has rules text and plays cleanly), plus
   the test of any new effect. Run `git status` and confirm that only the expected `data/cards/*.tres` files, and any new
   effect or status files, changed.
9. **Report**: cards created, updated and skipped (with the reason for each), new effects added, and questions still
   open. Then follow the project's PR workflow: screenshots, review for new effect code, and merge.
