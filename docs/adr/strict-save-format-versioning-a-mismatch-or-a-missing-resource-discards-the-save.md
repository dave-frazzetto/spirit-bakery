---
type: Architecture Decision Record
title: 'Strict save format versioning: a mismatch or a missing resource discards the save'
description: SAVE_VERSION bumps on any shape change; a different version, a corrupt file or any missing resource discards the save and the main menu says so once.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-15T15:49:50Z
status: stable
lifecycle: accepted
deciders: []
---

# Strict save format versioning: a mismatch or a missing resource discards the save

## Status

Accepted

## Context

This is a prototype whose data changes freely; migrating old saves is not worth the code.

## Decision

`SaveFile.SAVE_VERSION` is an int bumped whenever the saved shape changes. At launch `SaveGame.load_at_boot` discards
the save (deletes the file) and raises a one-time notice for the main menu when the version differs, the file is
unreadable, or `GameStateCodec.decode` finds anything missing or malformed (a card path that no longer loads, an
unknown recipe, ingredient, drink, upgrade, familiar, star or scene id, a wrong type, an order index out of range).
Decode is two-phase: everything is validated into locals and GameState is written only when nothing failed, so a
refused save leaves the new-game state untouched. Story flags are free-form and not validated.

> Amended 2026-12-30 by ADR `internal-names-match-player-facing-names-and-renamed-saved-ids-are-mapped-on-load`: an ingredient, recipe,
> drink, upgrade or star that was only renamed is mapped to its new id and does not discard the save.

## Consequences

Designers can rename or delete content without a migration; the cost is that such a change erases saved games, and
the author must bump `SAVE_VERSION` when changing the shape.
