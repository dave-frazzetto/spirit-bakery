---
type: Architecture Decision Record
title: The fight camera reframes at once on every spawn and death and only the camera moves
description: A spawn or a death re-frames the fight camera immediately (short ease scaled by speed, a snap when instant) in depth, mirrored and flat-row fights; the camera pulls back until every living enemy and its badges fit the play area, up to a raised safety-net distance that warns when hit; no actor is ever moved; a spawn without a spawn place takes a fallen enemy's spot or the end of the row.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-24T17:18:21Z
status: stable
lifecycle: accepted
deciders: []
---

# The fight camera reframes at once on every spawn and death and only the camera moves

## Status

Accepted

## Context

Enemies sometimes stood off screen and could not be targeted, mostly after a mid-fight spawn. A spawn only marked the
frame dirty and the camera re-framed at the next player turn, so a split caused by the player's own card stayed
unframed for the rest of that turn; the flat-row fallback never re-framed at all (its camera was the follow camera, not
the fight rig); a spawn with no spawn place stood on a fixed fan next to its spawner, often on top of another enemy; and
past `FightCameraSettings.max_distance` (40 m) the fit failed silently.

## Decision

One rule: whenever the player can act, every living enemy (feet, head and badge anchor) is inside the play area
(`CameraSettings.frame_rect`, right of the sequence column and above the hand; checked at 1920x1080, 2400x1080 and
1440x1080, kept as data, not derived from UI nodes, so `core/world` stays free of combat UI).

- `ShotPlan` plans HOME on `ENEMY_SPAWNED` and `ENEMY_DIED` whenever the stage's frame is dirty, at once (the combat
  scene names it right after `add_enemy_actor` / `play_death`), in the player's turn and the enemy turn, at every speed:
  the home ease scaled by playback speed, a snap when instant or with camera movements disabled. The turn-start HOME
  stays as the safety net. Input still opens only after `_settle_camera`, so aiming waits for the camera.
- `WorldCombatStage.play_death` marks the frame dirty while enemies are left (the last death leaves the camera to the
  victory ease), so the camera comes back in when the group shrinks.
- The flat row and the nobody-moves fallback hold the camera through the rig too (`FightCameraRig.go_flat`: the follow
  lens framing the actors, the same framing as before), so the same `ease_home(points)` re-frames every formation.
- Only the camera moves: the fit pulls back until everyone fits. `max_distance` is raised to 80 m as a safety net, and
  `go_home` / `go_flat` / a re-frame `push_warning` with the room and encounter when even that does not fit.
- A spawn with no spawn place takes the spot of a fallen enemy no living enemy stands near, else one row spacing past the
  enemy at the far end of the row, away from the witch. Nobody already standing moves.

## Consequences

Every spawn and death costs a short camera ease (0.25 s at x1); flights and badges follow the actors during it, as
they read live anchors. A far pull-back shrinks actors and badges and may show walls past the abyss backdrop; the warning
says which layout to fix. The flat row still fades no props, so a row-end spawn can stand in front of a prop. Nothing is
saved; no balance numbers change.
