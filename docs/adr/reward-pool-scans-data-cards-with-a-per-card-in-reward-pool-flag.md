---
type: Architecture Decision Record
title: Reward pool scans data/cards with a per-card in_reward_pool flag
description: 'RewardPool no longer holds a hand-kept card list: it scans data/cards (shared CardLibrary, same scan as the Grimoire) and keeps cards whose In reward pool checkbox is on, never tokens, hexed or Legendary cards.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-16T07:52:04Z
status: stable
lifecycle: accepted
deciders: []
---

# Reward pool scans data/cards with a per-card in_reward_pool flag

## Status

Accepted

## Context

`data/dungeon/reward_pool.tres` held a hand-kept list of cards. Every new card (and every card that must stay out, such as the starter deck's) meant editing that list, and it drifted: Cuddle Up and Beauty Sleep were never in it. The Grimoire already lists cards by scanning `data/cards` (ADR `grimoire-lists-every-card-by-scanning-data-cards`).

## Decision

- `CardData.in_reward_pool` (default true, the "In reward pool" checkbox) says whether a card may be offered. It is off for the starter cards (Moonlight Beam, Pillow Punch, Dreamcatcher, Moon Protection) and the enemy-only Spore.
- `RewardPool` has `scan_dir` (`res://data/cards` in the shipped `reward_pool.tres`) and `available_cards()`: the scan, filtered to `in_reward_pool` cards, never a token, hexed or Legendary card, no duplicates. The scan is the shared `CardLibrary.load_cards` (`core/data_types`, also used by `GrimoireQuery.load_cards`), `ResourceLoader.list_directory`, so it works in exported builds with remapped `.tres` files.
- Tests and sims stay free of designer data by injecting `RewardPool.cards` (an unsaved list used instead of the scan when not empty); a pool with neither is empty.
- The card importer has a `reward` CSV column (blank keeps the value, new cards are in the pool, `no` takes a card out) that sets the field. The rarity odds exports are unchanged.
- Callers (`RewardGenerator`, so Obi's level-up offers and the bone shop stock) read `available_cards()`.

## Consequences

- A new card is in the pool the moment its file exists; keeping one out is one checkbox (or `reward = no` in the CSV).
- The pool is no longer visible in `reward_pool.tres`; the Inspector shows the folder and the card files show the flag.
- Alternative rejected: keeping the list and adding a test that every card is listed or excluded, which still needs a hand edit per card.
