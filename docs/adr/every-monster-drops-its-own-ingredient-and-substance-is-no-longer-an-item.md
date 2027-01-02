---
type: Architecture Decision Record
title: Every monster drops its own ingredient and Substance is no longer an item
description: EnemyData names one drop (ingredient and amount); a won fight gives the sum of its authored monsters' drops into GameState and the run record before the save; Substance leaves recipes, drops, counters and the lost-run exception and stays only in the story
tags: []
generated:
  by: arkouda/0.8.0
  at: 2027-01-02T10:00:36Z
status: stable
lifecycle: accepted
deciders: []
---

# Every monster drops its own ingredient and Substance is no longer an item

## Status

Accepted. Supersedes `substance-as-a-non-spoiling-ingredient-and-rewards-by-tier` (PRD `ingredients-from-monsters`, Trello 177).

## Context

Ingredients came from gathering spots and Substance from fights, so a fight paid the same whatever was fought. The owner wants
every monster to be worth chasing for what it drops, easy to tune on the monster's own file, and Substance kept for the story.

## Decision

- `EnemyData` has a Drop group: `drop_ingredient` (empty = nothing) and `drop_amount`. A monster's rarity is its ingredient's
  rarity; there is no second rarity field. Usual amounts: common 2, uncommon 2, rare 1, the miniboss 3.
- A won fight gives the sum of the drops of the monsters written in its encounter (`IngredientDrops.fight_drops`). Monsters that
  appear during the fight drop nothing, as they give no bones. The prologue, a lost fight and the Abyss Devourer give nothing.
- The drops go into `GameState` and the run's record in the same step as the win, before the save of the won fight, so
  Continue never loses or doubles them. Showing them is presentation and comes later.
- Substance is no longer an ingredient: not in recipes, drops, counters or the summary, and a lost run has no exception for it. Every
  ingredient in the game spoils. Story lines that speak of Substance stay as they are.
- `IngredientData.spoils` and `GameState.spoil_all_ingredients(keep)` stay as a general rule without a user for now.
- From the superseded ADR these points still hold: the card rarity `UNCOMMON` and its "medium" alias in the card import. Its reward
  tiers were already replaced by `reward-rarity-by-map-depth-for-every-fight-and-the-shop`.
- `SaveFile.SAVE_VERSION` goes to 11; old saves are dropped.

Rejected: a drop table per fight role (the old Substance rule: says nothing about the monster); a list of drops with chances (the
owner wants one clear drop; rarer ones come from rarer monsters, ADR `a-rarer-monster-is-a-small-file-over-its-base-resolved-into-one-runtime-copy`).

## Consequences

- A designer changes what a monster gives on its own file.
- Fights with several monsters pay more ingredients; most roaming fights become single monsters in a later step.
- Until the gathering spots go (a later step), ingredients come from both, so there are more of them than planned. No balance round.
- The economy sim counts the real drops of each won fight; its published numbers are from before.
