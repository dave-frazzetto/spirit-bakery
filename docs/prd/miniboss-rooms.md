---
type: Product Requirements Document
title: Miniboss rooms
description: Every room between the edge and the final room holds a perk or the miniboss; a miniboss room is a normal room with a den holding one hard extra fight, optional like a perk, that pays bones and a pick of three rare cards; one per map, a second by chance
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-20T09:00:00Z
status: stable
lifecycle: approved
owner: []
decisions:
  - miniboss-rooms-replace-plain-combat-rooms-and-pay-a-rare-pick
---

# Miniboss rooms

## Status

Approved, one slice: the miniboss kind and room, the reward flow, and the removal of plain combat rooms. A balance pass with the
route sim follows as its own slice.

## Problem

A generated map holds plain combat rooms next to the perk rooms. A combat room has nothing but fights and gathering, so the
choice between doors is mostly "which perk do I want". Nothing in the dungeon is a deliberate risk with a reward: a fight is
never worth walking into on purpose.

## Requirements

> Amended 2027-01-02 (PRD `ingredients-from-monsters`): a miniboss also pays the ingredients of its monsters, and Substance is gone (Non-goals).

- FR-1 There are no plain combat rooms. Every node between the edge of the abyss and the final room holds a perk (cauldron,
  campfire, altar, shop) or the miniboss. The edge keeps its hand-made fight (its kind is `START`, formerly `COMBAT`; only the edge uses it).
- FR-2 A miniboss room is stitched like today's combat room: the same fights per level (the guards of its doors plus optional
  enemies, `generation_settings.tres`), the same gathering spots and the same chance of a well. Its way also leads to one den
  section, deep in the room and out of the first camera view, like the feature chamber of a perk room. Only a miniboss room may
  hold a den, as only the final room may hold the boss hall.
- FR-3 The den holds one enemy group, the miniboss, with a hard encounter picked from the encounter ramp (`as_miniboss` entries,
  per level range). The fight is optional: it blocks nothing, the player walks into it by choice. Beating it pays the bones of
  any fight (the encounter's enemies times the per-enemy bones, so a bigger fight pays more, and the bones count as Obi's EXP as
  usual), and one pick of three cards that are all rare.
- FR-4 The rare pick opens after the level-up offers the fight's bones earned, in the same crystal ball with the words "MINIBOSS
  SLAIN!". It can be skipped like any offer and the Keen Eye reroll keeps rare cards. The pick is saved with the run: a save
  during the closing lines, the bone flight or the pick itself gives it back on Continue. It is never the forced Moonlight offer.
- FR-5 A map has `miniboss_count` miniboss rooms (1) and, by `miniboss_extra_chance` (25%), one more, on levels
  `miniboss_levels` (3 to 5). They obey the map rules of every kind: never on two linked nodes, never two on one level. A
  miniboss never replaces the campfire a route needs before the final room.
- FR-6 The other kinds are picked with equal weights among the kinds the rules still allow (the shop is capped at one per
  route). A node with no kind left makes the map seed fail and the next seed is tried.
- FR-7 The map check refuses a plain combat room in the middle, a wrong number of minibosses and a miniboss outside its levels.
- FR-8 The overview map shows the miniboss with its own colour, glyph and label. The route sim plays the den's fight when the
  witch has at least `miniboss_min_health` of her max health and takes the rare pick.
- FR-9 The save version is bumped (the run now stores its owed rare picks).

## Non-goals

- New enemies or enemy art: the hard encounters are made of the existing enemies (up to four).
- A forced fight: the den never blocks a door or the way to the exit.
- Rewards beyond bones and the rare pick (no extra substance, no relics).
- Retuning the enemy numbers and kind weights: a route sim pass follows.

## Success Metrics

- Every generated map passes the map check: each room between the edge and the final room is a perk or the miniboss, and the
  number and levels of the miniboss rooms follow the settings.
- Every miniboss room has exactly one den with a hard fight, and the player can leave the room without fighting it.
- Beating the den pays bones and one pick of three rare cards, and a save before the pick is taken gives it back on Continue.
- Unit tests cover these rules without pinning designer numbers, and the playthrough and no-soft-lock tests still reach the
  bakery.
