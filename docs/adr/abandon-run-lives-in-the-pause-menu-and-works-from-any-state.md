---
type: Architecture Decision Record
title: Abandon run lives in the pause menu and works from any state
description: The dungeon HUD drops its Abandon run button (and substance, bones, gathered count and depth text); the GameMenu corner button takes its top-right slot and offers a two-press Abandon run scene action that ends the run as lost from any state, mid-fight included.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-14T13:19:26Z
status: stable
lifecycle: accepted
deciders: []
---

# Abandon run lives in the pause menu and works from any state

## Status

Accepted

## Context

Playtest feedback (slice 51): the dungeon top bar was crowded (health, deck, substance, bones, gathered count, depth
text, Abandon run) and the abandon button sat beside Deck where it was easy to hit; it also only worked while exploring
or on the map, so a hopeless fight could not be left. The GameMenu corner button sat below the bar, overlapping the
world.

## Decision

- The HUD bar keeps health, Deck and an Inventory button (opens the inventory like `I` / Bag); substance, bones,
  the gathered count and the depth text go. Bones still fly after a won fight, to `DungeonHud.get_bones_target()`
  (the health bar until an EXP bar takes them); the inventory shows "Bones: N" during a run
  (`InventoryView.set_run_bones`).
- The GameMenu corner button sits in the bar's right slot for the `dungeon` and `prologue` scene ids (the combat
  overlay's Speed button moved left to clear it).
- `GameMenu.add_scene_action(label, action, confirm_label)`: with a confirm label an action needs two presses (the
  first relabels it, closing the menu disarms it). The dungeon run adds "Abandon run" / "Really leave?" (not in the
  prologue).
- `DungeonRun.abandon()` works from any state but ENDED: it cancels story beats, frees a running fight or perk overlay
  without its result, hides the reward picker and banner, ends the run as lost (no Obi line, gathered items kept) and
  goes to the bakery.

Amended by `the-dungeon-hud-counts-bones-and-ingredients-beside-the-meters-the-bag-is-the-inventory-button`: the bar
counts the spendable bones beside the health bar again, and the bag button replaces the Inventory text button (and the
touch Bag button).

Amended by `abandoning-the-first-run-teaches-the-cauldron-through-a-flag-only-story-beat-fired-at-once`:
the first abandoned run of a new player gets Obi's lines and the cauldron glow at home.

Amended by `a-lost-run-brings-home-three-kinds-and-an-abandoned-run-never-happened`:
the pause menu asks "Are you sure?" and says what is lost instead of wanting a second press, and abandoning brings back the state
from before the run (nothing gathered is kept, the day's expedition is open again). A run that is already lost cannot be abandoned.

## Consequences

- A fight can be left mid-turn; the run ends as not won and leaves nothing behind.
- Pending coroutines of the run (story waits, bone flight) stop on an `_abandoned` flag.
- Other scenes can add menu actions that ask first.
