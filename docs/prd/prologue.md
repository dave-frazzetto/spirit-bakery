---
type: Product Requirements Document
title: Prologue
description: New Game opens with a short playable cold open at the edge of the abyss (fall in, banter, an unbeatable 5000 HP monster ambushes the witch, who fights back with a deck of her own) that ends in a 'Some time earlier...' flashback to the narrative intro, touching no persistent progress.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-04T15:05:18Z
status: stable
lifecycle: approved
owner: [owner]
decisions:
  - prologue-is-a-mode-of-dungeonrun
  - story-beats-selected-from-data-by-a-story-director
  - abyss-edge-start-room-and-one-time-obi-onboarding
  - dungeonrun-host-owns-the-run-state-for-the-whole-run
---

# Prologue

## Status

Approved

## Problem

New Game went straight into the narrative intro (a dialogue over a backdrop). The owner wants the game to open on
action instead: a short playable cold open in the abyss that the player cannot really win, which then flashes back to
the intro ("Some time earlier..."). It must not introduce mechanics too early (sequences are taught later by Obi's
one-time tip) and must not change any progress.

## Approach

New Game routes to scene id `prologue`: the dungeon host (`DungeonRun`) in prologue mode, configured by
`data/dungeon/prologue.tres` (`PrologueSettings`). It plays the existing abyss edge room from a one-stop map
(`data/dungeon/prologue_map.tscn`) with the Abyss Devourer alone as the door guard, then routes to the unchanged `intro`.

## Requirements

1. New Game (main menu) resets `GameState` and opens the prologue on every new game; the intro is no longer the first scene.
2. The room is its own `data/dungeon/unique_rooms/prologue_room.tscn`: a dark copy of the abyss edge whose door looks like a
   door but leads nowhere (the prologue map is one stop, not connected to the dungeon). No new art.
3. The witch and Obi fall into the room from above (camera holds the landing view, they drop in from the top of the screen).
4. Dialogue `prologue_arrival` plays; both speakers are shown as "..." (characters `obi_prologue`, `witch_early`):
   Witch "Oof, we almost died there." / Obi "No, we didn't. We totally had everything under control." / Witch "Like,
   can we go home now?" / Obi "Oh, come on, can we push a little bit more?" / Witch "Like, mm, okay, but just a little bit more."
5. The player then walks the witch toward the door (door 0). The enemy is invisible until she comes within
   `ambush_radius` of it: it pops in, the camera frames the fight and `prologue_ambush` plays (the monster, shown as
   "???" (character `prologue_monster`): "WRAAAAAA" / the witch: "I knew it..."), then the fight starts.
6. The fight must feel epic and hopeless: encounter `prologue_abyss_devourer`, the Abyss Devourer alone (a monster used
   only here, drawn far larger than any other, 5000 HP). It only attacks, harder every turn, so that the witch falls
   around turn 3 or 4: an undefended witch on turn 3, and the fourth attack kills through any block she can raise. The
   witch has `GameState.max_health` max health but starts at `start_health`. Deck `data/decks/intro.tres` ("Intro deck"):
   Supreme Blast x4 (100 damage), Recharge x2 (draw 2 cards), Mana Shield x4 (5 block), cards made only for the
   prologue (`data/cards/prologue_*.tres`, `hidden` and out of the reward pool, so never offered, sold or listed). All
   cost 1, so no sequence can form. No sequence tip. The defeat is not scripted.
7. Lost: Obi's `obi_defeat` does not play; everything fades to black first (the `prologue_defeat` beat's fade), then the witch
   ("...") says "How did I get myself into this?" (`prologue_defeat`) over the black, as a thought; then the screen fades to black with "Some time earlier..." and the `intro` scene plays (then the bakery as before).
8. Won: no reward, bones or line; straight to the fade, the text and the intro.
9. A Skip button (mouse and touch), visible during the whole prologue, jumps to the fade and the intro; it ends any
   dialogue, drops a running fight and never routes twice.
10. Nothing persistent changes: no `run_started` / `run_ended`, `GameState` deck, ingredients and flags untouched, no
    story flags, no encounter intro. No map, inventory, deck or abandon during the prologue (the HUD shows only how to walk).
11. Every number and text is designer data: `PrologueSettings` holds the structure (map, deck, start health, fall height
    and time, ambush radius and pop-in, flashback fade, hold time and text, next scene); the lines (items 4, 5 and 7) are
    story beats in `data/story` with the condition `run_mode == prologue` (`prologue_arrival` on `room_entered`,
    `prologue_ambush` on `fight_starting`, `prologue_defeat` in slot `defeat_line` on `fight_lost`, overriding the
    default `obi_defeat` by specificity; ADR `story-beats-selected-from-data-by-a-story-director`).

## Non-Goals

- New art or a new room. Winning: it is out of reach, though a forced win still goes on to the intro.
- Saving that the prologue was seen or letting the player skip it from the menu (it plays on every New Game).
- Changing the intro scene or the bakery onboarding.

## Success Metrics

- New Game -> prologue -> intro -> bakery works lost, won and skipped (integration test `test_prologue_flow`).
- No sequence can be formed with the intro deck; the persistent deck after the prologue equals the starter deck.

## Open Questions

- Whether the prologue should be skippable for returning players from the main menu (for now: the Skip button).
