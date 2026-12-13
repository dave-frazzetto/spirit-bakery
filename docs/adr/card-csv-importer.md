---
type: Architecture Decision Record
title: 'Card CSV importer: GDScript editor plugin, CLI and Claude skill'
description: One node-free GDScript CardCsvImporter (addons/card_importer) plans and writes card .tres files from a CSV; an editor window, a headless CLI and the import-cards Claude skill share it; effects are discovered from CardEffect scripts.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-01T09:43:18Z
status: stable
lifecycle: accepted
deciders: []
---

# Card CSV importer: GDScript editor plugin, CLI and Claude skill

## Status

Amended by [dreams-cards-authored-as-a-csv-in-data-cards-with-tokens-in-data-cards-tokens](dreams-cards-authored-as-a-csv-in-data-cards-with-tokens-in-data-cards-tokens.md): new columns, token rows, card references, and data/cards/dreams_cards.csv kept as a plain file.


Accepted

## Context

Designers write cards in spreadsheets. Each card is a `CardData` `.tres` with inline `CardEffect` sub-resources
(ADR `effect-library-resources`), which are slow and error-prone to build by hand in the Inspector. Batches must not
silently overwrite cards that already exist, and they must flag abilities the effect library does not have. The same
import has to work for people without Claude, inside the Godot editor, and for Claude, from the command line.

## Decision

- **GDScript, inside the project**, not an external Python/Node script. The importer builds real `CardData` and effect
  objects and saves them with `ResourceSaver`, so the `.tres` output, uids and sub-resources are exactly what the
  editor writes. It needs no second copy of the data model.
- **One node-free class**, `CardCsvImporter` (`addons/card_importer/card_csv_importer.gd`), works in two steps.
  `plan(csv)` saves nothing and gives every row a status: `new`, `unchanged`, `update` (an overwrite needing approval,
  with a field diff) or `error` (with codes such as `unknown_effect`, `bad_value`, `name_taken` and `duplicate_id`).
  `apply(plan, approved_updates, skip_ids)` writes only the `new` rows and the approved `update` rows. An update writes
  into the existing resource, so uid, art and unlisted fields survive. A card listed twice in a CSV is an error on
  every copy.
- **The effect vocabulary is discovered, not hard-coded.** It is every non-abstract global class extending
  `CardEffect` outside `tests/` and `addons/`, named by its class minus `Effect` in snake_case, with its exported
  properties (and their ranges and enums) as parameters. Effects are written in a cell as
  `damage(6, target=opponent_all); gain_sugar(1)`. Statuses are referenced by id or file name.
- **Three front ends over that one class.** The `Card Importer` editor plugin adds Project > Tools > Import Cards
  from CSV, a window with a colour-coded table, plain-language problems, a diff and an opt-in tick plus a confirmation
  for overwrites. `import_cards.gd` is a headless CLI with a dry run by default and `--apply`, `--overwrite`, `--skip`,
  `--json`, `--catalog` and `--template`. The `.claude/skills/import-cards` skill normalises free-form spreadsheets,
  asks the user about overwrites and missing abilities, and implements approved new effects.
- The importer never edits decks or the reward pool; adding cards to them stays a deliberate Inspector edit.

## Consequences

A new effect script can be imported once the class cache is refreshed; the importer itself never changes. Tests cover
the importer rules on temporary folders (`tests/unit/test_card_csv_importer.gd`), never on `data/`. CSV files must live
outside the project, because Godot imports `.csv` under `res://` as translations. The editor loads non-tool resources
with full scripts in Godot 4.7, but the importer still calls `describe()` only on live copies to stay safe in the
editor. The cell syntax is a small DSL that designers have to learn; the window's Help lists every ability and value.
