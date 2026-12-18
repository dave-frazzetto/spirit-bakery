---
type: Architecture Decision Record
title: Fight line-up repositions actors on open floor
description: At fight start the room world moves the witch, Obi and the enemy group into one ordered row on the nearest open floor, spread so combat badges never overlap, then frames it; amends the overlay ADR's 'actors are never moved'.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-02T15:00:18Z
status: stable
lifecycle: accepted
deciders: []
---

# Fight line-up repositions actors on open floor

## Status

Accepted. Amended 2026-12-18 by `fights-are-staged-in-depth-with-a-still-home-shot-enemy-turn-camera-shots-and-2d-card-flights-through-combatstage` (slice 1): the one ordered row is now the fallback. The first choice is a two-row depth formation (party south, enemies north in two rows of at most two, mirrored as the second choice), actors hop into their places, enemy badges sit above their heads in depth, and a spawned enemy takes the first free place of the plan.

## Context

Fights in the dungeon run as an overlay on the live room (ADR `combat-overlay-through-combatstage-and-scenerouter-instantiate`),
which decided that actors are never moved: the camera only framed the witch, Obi and the group where they stood. Depending on
where the witch touched the group (a corridor, a door against the north wall, beside the group instead of in front of it),
the actors stood in odd orders, the camera had no room to zoom in, and the screen-space badges (health, intent, statuses)
overlapped each other and the actors. QoL SDD (`SDDs/5_quality_of_life.md`): the fight space must be wide enough, the
characters in order, their boxes never overlapping, repositioned as needed when the fight starts.

## Decision

- At fight start `RoomWorld.frame_fight` lines the fight up before framing it: one row on the ground, Obi then the witch on
  the left, a gap, then the enemies in encounter order (front enemy nearest the witch), all on the same depth so the
  camera (no yaw) shows a tidy left-to-right line. Actors glide there in the same time as the camera glide.
- The row is centred on the open floor nearest the midpoint between the witch and the group: the floor is the union of the
  layout's `GroundPatch` rectangles; obstacles are every solid body (walls, props, closed doors, other enemies) and every
  trigger watching the witch (doors, pentagram, enemy triggers, reach areas) except the fought group's own, read as x/z
  rectangles from their collision shapes. The witch's straight glide to her slot must cross no solid, so the row never lands
  across a wall. A comfortable margin is tried first, then a minimal one; when the widened row fits nowhere the last row that
  fitted is used, and when no row fits at all nobody moves (the camera only frames, the old behaviour).
- The row is spread until neighbouring badges of the same band (allies' badges hang under their feet, enemies' stand on
  their heads) are at least `badge_width_px + badge_gap_px` apart once the camera frames it, using the camera's own
  framing maths at the would-be camera position. Works for any group size, no maximum is hardcoded.
- Pure geometry (slot offsets, footprint, clear-anchor search, spread factor) is the node-free `FightFormation`
  (`features/dungeon/logic/`, unit tested); tunables are `FightLayoutSettings` (`data/dungeon/fight_layout.tres`);
  framing stays `FollowCamera.frame_rect` / `frame_min_distance`.
- After the fight Obi follows again from where he stands, the witch stays at her (clear) slot, a lost fight sends the
  group's actors back to their places, a won one hides the group as before.
- This amends the overlay ADR's "Actors are never moved for the fight"; the `CombatStage` contract is unchanged.

## Consequences

Fights read the same wherever they start and badges never overlap, at the cost of the witch ending the fight a few metres
from where she touched the group (always on open floor, outside triggers). The badge width is duplicated as a dungeon
tunable (the combat scene's `CombatantView.badge_width`) because the line-up is planned before the overlay exists. Rooms
with no reachable open floor large enough fall back to the minimal margin, then to not moving anyone (the old behaviour). Rotated
ground patches or colliders are approximated by their axis-aligned bounds.
