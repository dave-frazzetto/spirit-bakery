---
type: Architecture Decision Record
title: Internal names match player-facing names and renamed saved ids are mapped on load
description: A content file and its id are the name the player reads in snake_case; a test catches drift; a renamed id that is written in saves gets a line in RenamedIds, which the save readers apply, instead of a SAVE_VERSION bump
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-30T20:21:20Z
status: stable
lifecycle: accepted
deciders: []
---

# Internal names match player-facing names and renamed saved ids are mapped on load

## Status

Accepted (owner decision, SDD 15 "Abyss Devourer two-phase boss fight", section "Note: internal names must match player-facing names").

## Context

The final boss was shown as the Abyss Devourer and lived in files called `brood_queen`; the star Moonstruck had the id
`might_desperation`; Ghostwheat was `flour`. Earlier ADRs kept old ids on purpose, because ids are written in saves and a
save with an unknown id is discarded.

## Decision

- Internal names match player-facing names. A content file and its id are the display name in snake_case. Refactoring is
  always allowed to keep them in sync.
- Allowed around the name: `prologue_` and `_hexed` on a card, `_prologue` and `miniboss_` on a fight, and the enemy's short
  name in front of an enemy action (`beetle_curl_up`). The possessive "'s" and a leading "The" are left out (`obi_heart`,
  `lantern`), and "and" is free in an encounter's name.
- `tests/unit/test_names_match.gd` compares the names. It pins none of them. Cases without a decision are in its
  `UNDECIDED` list.
- An id that is written in saves (ingredient, recipe, drink, upgrade, star) and is renamed gets a line `old -> new` in
  `RenamedIds` (`core/save/renamed_ids.gd`). `SaveReader`, `GameStateCodec`, `ShopCustomer`, `DaySummary` and `RunSave` pass
  saved ids through it. `SAVE_VERSION` is not bumped, so old bakeries load and are written back with the new names. This
  is the one exception to ADR `strict-save-format-versioning-a-mismatch-or-a-missing-resource-discards-the-save`.
- Not covered by the table: cards are saved as file paths, and the encounters of `data/dungeon/encounter_ramp.tres` are part
  of the fingerprint of a saved run. Renaming one of these still discards such a save. The first renaming touched none.

Rejected: a `SAVE_VERSION` bump (deletes every bakery), and changing the display names back to the old ids.

> Amended 2027-01-02 by ADR `every-monster-drops-its-own-ingredient-and-substance-is-no-longer-an-item`: fights of one monster carry its full
> name (`giant_bat`), so the `_lone` cases are decided and left `UNDECIDED`.

## Consequences

- A display name changed in the Inspector makes the test fail until the file and the id follow.
- `RenamedIds` only grows until the next version bump, which may empty it.
- Older ADRs use the old names; they are history. They are only corrected where they give a path to a file.
