---
type: Architecture Decision Record
title: Aiming picks the nearest enemy with stickiness and a thumb offset on touch
description: A dragged card that hits one enemy aims at the living enemy whose aim point is nearest the pointer anywhere on the battlefield (mouse and touch), sticky until another is 15% nearer; on touch measured 90 px above the finger; the hand, sequence column and sacrifice box still win; a tap uses the exact point within a reach
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-24T19:49:29Z
status: stable
lifecycle: accepted
deciders: []
---

# Aiming picks the nearest enemy with stickiness and a thumb offset on touch

## Status

Accepted

## Context

With four enemies in a fight, aiming a card on a phone was hard (Trello "when there are 4 multiple enemies in an
encounter targeting one on phone becomes rly hard"). Every enemy had a rectangular drop zone (its badge column
plus padding over its actor) and `DragController.zone_at` returned the first one under the pointer in slot order:
in the gaps between rectangles the arrow snapped to nothing, and where they overlapped the front enemy always won,
even with the finger nearer another one. On touch the thumb also covers the enemy it aims at.

## Decision

- While a card that hits one enemy (`CardData.hits_aimed_enemy()`) is dragged, the arrow snaps to the living,
  aimable enemy whose aim point (`CombatScene._aim_snap_point`, the same point the arrow draws to) is nearest the
  pointer, anywhere on the battlefield. Mouse and touch alike. Releasing it anywhere outside the hand, the
  sequence column and the sacrifice box plays it on that enemy; dropping it on the hand, on a HUD button (End
  Turn, the draw and discard piles: `DragController.cancel_area`) or a right click cancels.
- Sticky: once an enemy is picked, another takes over only when it is at least `CombatScene.aim_stickiness`
  (0.15) nearer than the current one, so the arrow does not flicker between two close enemies.
- On touch the distance is measured from a point `TouchSettings.aim_thumb_offset` (90 px) above the finger; the
  arrow tip is drawn at the picked enemy (or at that point when no enemy can be aimed).
- Tap-to-play on touch (`touch_tap_at`) uses the same nearest rule from the exact tap point, with no offset and no
  stickiness (a tap draws no arrow): like a drag release it plays anywhere on the battlefield; a tap on a HUD
  button (a cancel area) puts the selected card back, and a tap on the selected card deselects it.
- The rule is node-free (`AimPicker` in `features/combat/logic/`). `DragController` gets a per-drag `resolver`
  Callable and "resolvable" zones (the enemies): the excluded hand and the fixed zones (sequence, sacrifice) win
  first, then the resolver, then the resolvable rects and the fallback. Cards that do not aim keep the old rect
  zones. The zone is re-evaluated every frame of a drag (`DragController.refresh`), so a camera reframe or a spawn
  moves the pick without the pointer moving.

## Consequences

- With any number of enemies the arrow always points at an enemy while an aiming card is over the battlefield, the
  nearest one, with no gaps and no front-row bias.
- Releasing an aiming card over empty battlefield now plays it instead of returning it to the hand: accidental
  plays are a little easier; the hand stays the cancel area.
- In depth fights back-row aim points sit higher on screen, so the thumb offset can favour a back enemy when the
  finger rests on a front one; the offset and the stickiness are tuned by feel in the final balancing pass.
- The enemy rect zones still serve cards that do not aim and the tap's "on an enemy" check.
