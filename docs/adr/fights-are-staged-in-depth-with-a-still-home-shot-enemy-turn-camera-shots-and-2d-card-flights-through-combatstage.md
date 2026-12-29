---
type: Architecture Decision Record
title: Fights are staged in depth with a still home shot, enemy-turn camera shots and 2D card flights through CombatStage
description: Fights stand the party in front and the enemies in two rows behind, seen from a still low camera behind the party; a separate FightCameraRig owns the fight shots; enemy turns get push-ins and kicks, cards fly in a 2D layer; the old row and camera stay as the fallback.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-18T11:05:15Z
status: draft
lifecycle: proposed
deciders: []
---

# Fights are staged in depth with a still home shot, enemy-turn camera shots and 2D card flights through CombatStage

## Status

Proposed. Slice 1 is built in the first pull request; the rest of the decision lands in slices 2 to 4 (PRD `behind-the-party-combat-camera-and-card-flights`).

## Context

Fights lined everyone up in one flat row under the exploring camera (ADR `fight-line-up-repositions-actors-on-open-floor`). The owner wants a behind-the-party view with no scene change (SDD `SDDs/9_behind_the_party_combat_camera.md`, amended by the owner decisions in that file). The camera is a shared `@tool` script used by the shop front and by about twenty editor previews, so new fight behaviour must not leak into its follow path.

## Decision

Slice 1 (this pull request):

- **Depth formation.** The party stands south (+z), the enemies north (-z), the camera always looks north. Enemies stand in two rows, at most two in front and two behind, front row first in encounter order, the back row shifted half a step sideways. This replaces the SDD's single diagonal. A boss scales the spacing by its size scale.
- **Fallback order.** `FightFormation.Variant`: DEPTH, DEPTH_MIRRORED, ROW, NONE. The flat row keeps today's camera for the whole fight. No compressed variant. Tight corridors falling back is accepted.
- **Footprint.** A depth formation reserves a union of padded rectangles (the party, the enemy rows and a bridge across the gap), an L shape, so the mirrored variant really tests different floor. The row stays one rectangle.
- **Facing away.** The witch and Obi face away in the depth variants only. They keep facing away after the fight ends until `release_camera` starts the glide back, because the camera is still behind them during rewards.
- **A separate camera helper.** `FightCameraRig` (runtime, `core/world/`) holds all fight pose maths and reads `data/world/fight_camera_settings.tres`. `FollowCamera` only gains glides of position, rotation and field of view and framing maths that take a rotation and field of view as arguments. The home shot is exactly north, translated toward the enemy side.
- **Badges.** In the depth variants enemy badges sit above their heads and the party's below the feet, chosen by a field in `fight_layout.tres`; the row keeps every badge below.
- **Spawns.** A spawned enemy takes the first free place of the plan (front before back), nobody moves.
- **Exit reset.** Every way out of a fight resets camera rotation and field of view, facing and hops. In instant mode, with a time of 0 and in headless runs everything is immediate.

Planned for the later slices, recorded here so the whole is one decision:

- **Enemy-turn shots** (slice 3): the combat scene names the moment (`play_shot`) and the stage decides what the camera does; a node-free `ShotPlan` decides shot, intensity and duration; push-ins and damage kicks on enemy turns only, a two state "Disable camera movements" switch (own ADR). As built: `Shot.VICTORY` exists but is slice 4; extra stage methods `clear_shots`, `get_shot_settings`, `is_depth_staged`, `is_frame_dirty`, `camera_ease` (+ `eased_home`); kicks are additive camera `h_offset` / `v_offset`; there is no shot for FIGHT_ENDED (exits call `clear_shots`).
- **Card flights** (slice 2): one 2D flight per card kind in the combat scene's own layer, aimed at `CombatStage.get_screen_point` each frame, so the combat feature stays world-agnostic.
- **Dressing** (slice 4, as built): bystander enemy groups fade for the whole fight and props only when they hide an actor in a depth fight (`FightFader` per-instance overrides, `FightOcclusion` oriented test, restored through `RoomWorld._end_fade_staging` on every exit; `ExitDoor` and `Pentagram` never fade), mist walls (`AbyssBackdrop`) shown in depth fights only, per frame badge sliding through `CombatStage.resolve_badge_anchors(sizes, delta, snap)` (the base class returns the raw anchors, so the Combat Test is unchanged; `WorldCombatStage` slides in depth fights), and `Shot.VICTORY`: a short ease towards the party under the Victory banner, held by the stage until `release_camera`, never in the flat row, with motion disabled, at instant, or on a loss.

**Amended** by
[dungeon scenery is flat drawings](dungeon-scenery-is-flat-pixel-drawings-on-the-3d-ground-with-the-walls-kept-as-invisible-collision.md):
a door's gate drawing fades when it hides an actor; the door's map icon and the pentagram never
do. Edge walls are no longer drawn, so they are not fade units; inner walls still are.

**Amended** (Trello #138, owner decision): in a fight of any formation every decoration (group `fight_decor`: props, gathering
spots, the room's feature, the well, clusters, finds, foreground, the icon on a gate) and every bystander enemy leaves completely, with its glow, and
comes back afterwards. Only walls and gates still fade because they hide an actor.
[Low walls and giant columns](the-dungeon-look-is-one-biome-resource-per-depth-drawn-as-flat-unlit-cut-outs.md)
turn see-through in every formation, and while exploring; a column in the way of a fight leaves completely.

## Consequences

- The shop front and the editor previews behave exactly as before; a unit test pins the framing equivalence.
- Fights in tight rooms keep today's look; a fit report shows how many groups fall back.
- Enemy badges above heads that overlap slide apart (slice 4).
- The prologue and the abyss edge fight use the same staging.
- New tunables live in two designer resources; the SDD, PRD and the amended ADRs are the written record.
