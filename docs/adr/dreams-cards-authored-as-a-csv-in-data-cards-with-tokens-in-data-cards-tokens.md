---
type: Architecture Decision Record
title: Dreams cards authored as a CSV in data/cards with tokens in data/cards/tokens
description: data/cards/dreams_cards.csv is the source of every card, kept as a plain file by a keep importer; the card importer gains the new flag columns and token rows go to data/cards/tokens and are hidden from lists (SDD 6 FR-1..FR-5).
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-13T12:49:16Z
status: stable
lifecycle: accepted
deciders: []
---

# Dreams cards authored as a CSV in data/cards with tokens in data/cards/tokens

## Status

Accepted. Amended by [card-lab-reads-and-writes-the-game-s-card-files-directly](card-lab-reads-and-writes-the-game-s-card-files-directly.md): the `.tres` files are the source and the CSV is removed.

## Context

The Dreams pool replaces every card (PRD `dreams-card-pool`, SDD `SDDs/6_dreams_card_pool.md`, FR-1..FR-5). Seventeen cards with new flags are much easier to author and review in one table than as hand-edited `.tres`, and the project rule is that cards come only through the card importer ([card-csv-importer](card-csv-importer.md)). One card, Sweet Dream, is created by another card and must never be a reward.

## Decision

- `data/cards/dreams_cards.csv` is the source of every player card (17 cards and the Sweet Dream token). Its sibling `dreams_cards.csv.import` sets `importer="keep"`, so Godot keeps it as a plain file instead of importing a translation; this is the one CSV allowed under `res://`.
- The importer reads the new columns `ethereal`, `moon_phase`, `moon_phase_cost` (0..9), `fits_anywhere`, `dynamic_cost` and `token`, an effects cell of `none`, and card references by id (`add_cards(sweet_dream)`: an existing card in either folder or a row of the same CSV; unknown id is `unknown_card`). Referenced cards are saved first and loaded back so the effect holds an external resource, never an embedded copy.
- A row with `token = yes` is written to `data/cards/tokens/<id>.tres`. `CardData.token` is hidden from the grimoire, the debug Cards tab, the Combat Test "All cards" deck and every reward and shop offer.
- `CardData.School` is `{NONE, DREAMS}`; Lullaby, Sleepwalk and Lucid are removed with every old card. Spore stays as the Brood Queen's enemy-only card (school NONE). Decks: starter Moonlight Beam x2, Pillow Punch x3, Dreamcatcher x3; intro (prologue) Pillow Punch x5, Dreamcatcher x3. Sleep, Charm, Echo, Once / Afterimage and Wildcard keep engine code and tests but no card.

## Consequences

- Amends [card-csv-importer](card-csv-importer.md) (its "no CSV under res://" rule has this one exception) and [reward-offers-lean-toward-the-decks-dream-schools](reward-offers-lean-toward-the-decks-dream-schools.md).
- Changing a card means editing the CSV and re-running the importer with `--overwrite`.
- Scans that list cards must accept only `.tres` and skip the CSV and the tokens folder.
- Alternative rejected: hand-written `.tres` files, against the project rule.
