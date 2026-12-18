---
type: Architecture Decision Record
title: Combat overlay through CombatStage and SceneRouter.instantiate
description: Fights in the dungeon run as the unchanged combat scene instanced over the world with a CombatStage; the combat scene stays world-agnostic.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-02T11:44:52Z
status: stable
lifecycle: accepted
deciders: []
---

# Combat overlay through CombatStage and SceneRouter.instantiate

## Status

Accepted. Amended 2026-12-18 by the same ADR (slice 1): `WorldCombatStage` decides badge anchors per slot (`is_anchor_below`: enemies above their heads in the depth formation). Amended 2026-12-18 (slice 2): `CombatStage.get_screen_point(slot)` (base class: `Vector2.INF`; `WorldCombatStage`: the middle of the actor's body on the screen) is where a card flight lands, read every frame; `play_cast` gains a `landing_delay`. Later slices add stage methods for enemy-turn shots (that amendment is written then).

## Context

Fights now start in the middle of a walkable room, and the player should keep seeing the actors. The combat feature must not learn about the dungeon, and the dungeon may not load another feature's `.tscn` (rule in `CLAUDE.md`). Combat rules must stay untouched.

## Decision

- `CombatStage` (`core/data_types/combat_stage.gd`, RefCounted, no-op base) is the contract between combat and any host world: slots `WITCH=-1`, `FAMILIAR=-2`, enemies `0..n-1`; `get_screen_anchor(slot)`, `get_screen_point(slot)`, `is_anchor_below(slot)`, `play_lunge`, `play_hit`, `play_death`.
- `SceneRouter.instantiate(scene_id, payload)` builds a registered scene and calls `receive_payload` without switching. `DungeonRun` instances `&"combat"` this way and adds it to its overlay layer.
- The combat scene reads `CombatScene.KEY_STAGE` from its payload. With a stage it runs in overlay mode: transparent background, no battlefield art, badge-only `CombatantView`s (health, block, intent, statuses, popups) that follow the stage anchors every frame, activations and hits and deaths forwarded to the stage, a short fade-in and a Victory/Defeat banner, then `combat_finished(result)`. In overlay mode it never calls the router. Without a stage it behaves as before (`combat_test`, standalone).
- `WorldCombatStage` (dungeon) implements the stage over `RoomWorld`: anchors via `camera.unproject_position`, lunges and shakes by tweening the actors' sprites; `FollowCamera` frames the actors into a screen rect clear of the card UI. Actors are never moved for the fight (amended by `fight-line-up-repositions-actors-on-open-floor`: they now line up on open floor when the fight starts).

- `CombatStage.resolve_badge_anchors(sizes, delta, snap)` (SDD 9, slice 4) is the badge placement hook: the base returns the raw anchors, a world stage may slide overlapping badges apart; the scene never knows how.

## Consequences

Combat and dungeon stay independent: either can change without the other as long as `CombatStage` holds. Any future host (a town, a boss arena) can reuse the overlay. The combat scene gained one mode switch, covered by the existing scene tests plus overlay tests. Badges can overlap actors in tight groups; spacing and framing are exports.
