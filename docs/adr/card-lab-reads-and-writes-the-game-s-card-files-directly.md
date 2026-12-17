---
type: Architecture Decision Record
title: Card Lab reads and writes the game's card files directly
description: 'The .tres files in data/cards are the only source of the cards: the Card Lab page reads them through the importer''s export and, run locally, saves them back through the importer; dreams_cards.csv is removed and design.csv keeps only builds, roles, planned cards and proposed changes.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-17T10:06:27Z
status: stable
lifecycle: accepted
deciders: []
---

# Card Lab reads and writes the game's card files directly

## Status

Accepted. Amends [dreams-cards-authored-as-a-csv-in-data-cards-with-tokens-in-data-cards-tokens](dreams-cards-authored-as-a-csv-in-data-cards-with-tokens-in-data-cards-tokens.md): its CSV is no longer the source of the cards. The columns, flags and folders it defines stay.

## Context

The owner tunes cards by hand in the Inspector, so `data/cards/dreams_cards.csv` drifted from the `.tres` files (the Spend bonus of Pillow Punch and Dreamcatcher was 4 in the CSV and 2 in the game) and importing it would have undone that tuning. The Card Lab page (card list and balance score) started with a third copy of the values. The owner asked for no CSV between the page and the project.

## Decision

- The `.tres` files in `data/cards/` are the only source of every card that exists. `dreams_cards.csv` is removed.
- `CardCsvImporter.export_rows()` (`import_cards.gd --export=<file>`) writes every card as importer cells plus its rules text. The public page gets this file when the web build is made; the local page gets it fresh on every load.
- `tools/card_lab/serve.py` (Python standard library, this computer only, a token on every write) serves the page next to the project. "Save to Godot" sends only the changed cells of existing cards through the importer's dry run, shows the differences and writes the ticked cards. Cells the owner did not touch keep the value in the file.
- `tools/card_lab/design.csv` holds what the game cannot: each card's build and role, whole rows of planned cards, and the differing cells of proposed changes. A proposal disappears once the game has the value.
- The importer puts a card file's uids back after an update, because Godot drops them when it saves outside the editor.

## Consequences

- Page, Inspector and game cannot disagree about a card that exists.
- Saving needs Godot and Python on the computer; the public page stays read-only, with a CSV download for a spreadsheet or for another computer.
- A planned card can be written to the game only when its abilities exist. Hexed versions are separate cards and are not changed with their base card.
- Alternatives rejected: a Godot web export of the editor tool (slow to load, no file access) and the browser's file access (it would need a second writer for `.tres` files).
