---
type: Architecture Decision Record
title: Gather reactions per spot kind, the grant lands when the animation ends with a flush on every exit
description: 'A gathering press uses the spot at once and plays a per-kind reaction (bush, tree, barrel from its decoration: Obi''s move, shake, particles, sound, poof); its ingredients are granted when the reaction ends and fly to the HUD bag, and every pending grant is flushed at once on a fight, exploring stop, room change, run end, save or quit.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-20T08:22:48Z
status: stable
lifecycle: accepted
deciders:
  - owner
---

# Gather reactions per spot kind, the grant lands when the animation ends with a flush on every exit

## Status

Accepted

Amended 2026-12-27: the bolt, the particles and the poof are hard-stepped pixel strips in palette colours, no longer soft
dots, and the particles are no longer tinted toward the ingredient
([platform effects](platform-effects-are-hard-stepped-pixel-strips.md)). Timing is unchanged.

## Context

Trello card #82 asks for an animation when gathering: Obi jumps or shoots magic, the gatherable shakes and disappears once
nothing is left, with a few animations, VFX and SFX per kind of interactable. Every gathering spot is one node type,
`GatheringSpot`; bush, tree and barrel differ only by their exported look (61 section instances plus the edge room's
runtime `RecipeSupplySpots`). Until now a press granted its ingredients at once (PRD `explorable-abyss` FR-3), showed a
floating "+N" above the spot and left a dimmed, still solid block. `RoomWorld.harvest` is called synchronously by tests,
playthroughs and sims. The run is saved at room level with each spot's presses left (ADR
`dungeon-resume-is-room-level-and-fights-restart-from-turn-1`).

## Decision

- **Three kinds, from the existing data.** `GatherFxSettings.kind_of(decoration)`: `TREE` is a tree, `BARREL_HOOPS` a
  barrel (the edge room's supply spots are barrels), anything else a bush. No scene edits, no new gatherable kinds, press
  counts unchanged.
- **One Resource for every tunable**: `GatherFxSettings` (`data/dungeon/gather_fx_settings.tres`) with one
  `GatherKindFx` per kind (Obi's move, bolt, timing, shake, particles tinted toward the yielded ingredient's placeholder
  colour, sound and pitch), the poof, the flight to the bag and the voices. No new player option.
- **Per kind**: bush = Obi hops and shoots a small bolt, rustle, leaf burst; tree = Obi rises and shoots a bigger bolt,
  heavy sway (the billboard tilts round its foot), falling leaves, creak and thud; barrel = Obi hops over with the mover
  (`play_hop_to`), stomps and hops back to the witch, rattle, wood chips, hollow knock. Pooled `CPUParticles3D`, bolt
  quads and `AudioStreamPlayer`s on the SFX bus (`GatherFx`), small counts for the Compatibility renderer; placeholder
  WAVs from `tools/sfx/generate_gather_sfx.py`. `WorldObi.following` is always given back: the move is cancelled cleanly
  when a fight starts, exploring stops or the room changes.
- **The press uses the spot at once, the grant lands when the reaction ends** (`GatherKindFx.grant_seconds`, about
  0.7 s). The node-free `GatherGrants` queue holds each pending press; `RoomWorld` advances it every physics frame and
  emits `gathered(bundle, spot, animated)` when one comes due. The spot cannot be pressed twice and its prompt is gone at
  once; the witch can walk on and press other spots, reactions overlap.
- **Flush on every exit**: `RoomWorld.flush_gathering()` grants every pending press at once, exactly once, when a fight
  starts, exploring stops (map, inventory, deck, any state change), the room is cleared, and the world leaves the tree;
  `DungeonRun` also flushes at the top of its save provider (every `SaveGame.save_now`, focus-out and quit saves run it
  before `GameState` is written) and when the run ends or is abandoned. So no save holds a used spot without its
  ingredients.
- **Unanimated stays synchronous**: `RoomWorld.animate_gathering` is off by default and in `DungeonRun`'s instant mode,
  the prologue and headless runs; then a press is granted inside `harvest()` exactly as before, so tests and sims are
  unchanged.
- **Icons fly to the bag**: on an animated grant `DungeonRun` (not the world) holds the bag count
  (`DungeonHud.hold_ingredients`), adds the ingredients (the Lucky Basket bonus included) and flies one `ItemIcon` per
  share from the spot's screen point into the bag (`GatherFlight`); each landing releases its units. This replaces the
  floating "+N" above the spot.
- **Gone spots**: every press shakes the spot; its last press ends in a poof and a shrink, then the spot is hidden and
  walkable (collision layer 0, deferred). The node is kept, so the save's spot keys and `RoomWorld._spots` stay stable;
  gone is `presses_left == 0`, so Continue restores it hidden with no effect. The reaction runs on the spot's own tween
  (never the billboard's shared one); fight fades only touch materials and modulate, and hidden props are skipped as
  blockers.

## Consequences

- PRD `explorable-abyss` FR-3's "reach GameState at once" now means: at once when unanimated, at the end of the reaction
  (or at the first flush) when animated; a defeat still keeps everything, because a fight always flushes first.
- A spot that blocked a path becomes walkable once gone; the room checks run at load, before any gathering, so they are
  unaffected.
- Visual tuning is data only. A future gatherable kind is a new decoration mapped in `kind_of` plus a `GatherKindFx`.
- Tests cover the node-free queue (granted once, flushed once) and the world's flush and gone-spot rules; the visuals are
  checked with the `tools/rooms/gather_fx_probe.gd` web screenshots.
