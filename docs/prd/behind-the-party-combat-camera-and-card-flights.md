---
type: Product Requirements Document
title: Behind-the-party combat camera and card flights
description: Fights are staged in depth with the party seen from behind, a still home shot, enemy-turn camera shots and one card flight per kind, in four slices; slice 1 is staging and the home shot.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-18T11:05:15Z
status: stable
lifecycle: shipped
owner: []
decisions:
  - fights-are-staged-in-depth-with-a-still-home-shot-enemy-turn-camera-shots-and-2d-card-flights-through-combatstage
  - fight-line-up-repositions-actors-on-open-floor
  - shared-camera-settings-with-editor-previews
  - combat-overlay-through-combatstage-and-scenerouter-instantiate
---

# Behind-the-party combat camera and card flights

## Status

Done. All four slices are built: fight staging and the home shot, card flights (FR-15 to FR-17), enemy-turn shots, kicks and the camera setting (FR-18, FR-19), and the dressing (FR-20 to FR-22). The Settings panel is reached from the in-game menu only, so it cannot be opened before the first fight (the main menu has no game menu); a main-menu Settings button is left to the owner.

## Problem

Fights start as a flat left to right row seen from above, which reads as a different, older game than the walkable 3D world around it. Card plays have no weight on screen, and enemy turns are small lunges seen from far away. The owner wants the feel of a behind-the-party battle camera (in the spirit of Clair Obscur: Expedition 33, camera only, no dodge or parry) with no scene change and no change to the combat rules. The full design is in `SDDs/9_behind_the_party_combat_camera.md`, amended by the owner decisions listed there.

## Approach

The fight stays an overlay on the live room. At fight start the party stands in front, seen from behind, and the enemies stand further away in two rows. A low home camera sits behind the party and stays still while the player acts. Later slices add card flights, enemy-turn camera shots, kicks and room dressing. When no depth formation fits, the fight falls back to today's flat row with today's camera. Fight camera work lives in a separate runtime helper, so the shop front and the editor previews behave exactly as before.

## Requirements

Slice 1 (this first pull request):

- FR-1: At fight start the witch and Obi stand nearest the camera (south), Obi beside the witch, and the enemies stand north of them. The camera always looks north from behind the party and never turns to suit a room.
- FR-2: Enemies stand in two rows, at most two in front and two behind (a fight never has more than 4 living enemies). Front row first, in the existing enemy order: 1 enemy stands alone in front, 2 stand side by side in front, 3 puts the first two in front and the third behind, 4 puts two and two. The back row is shifted sideways by half a step so each rear enemy shows between or beside the front two. Rows have no rules meaning.
- FR-3: A boss takes its place by order at its larger size, with spacing scaled by its size scale as today.
- FR-4: The formation search tries, in this order, the full size depth formation, the mirrored depth formation, then the flat row with today's camera, then today's "nobody moves". There is no compressed variant. Fights that fall back in tight corridors are accepted. Things in the way are not avoided by the search beyond today's rules (open floor, clear of walls, props, doors and other enemies, the witch's path crosses no solid).
- FR-5: The witch and Obi face away from the camera (placeholders: the same block without eyes, the hat stays). Enemies face the camera. Facing away applies only in the depth variants and lasts until the camera starts gliding back after the fight.
- FR-6: Actors hop to their slots (a short arc, a small squash on landing, a dust puff), all done within the existing fight glide time, in every variant that moves actors.
- FR-7: The home shot is a low tilt (about 18 degrees), closer than exploring, translated slightly toward the enemy side so the witch hides the enemies less, with its rotation exactly north. It frames the whole formation inside the free screen area and is completely still whenever the player can act. Its numbers live in `data/world/fight_camera_settings.tres`.
- FR-8: In the depth variants enemy badges (health, block, intent, statuses) sit above their heads, and the witch's and Obi's badges stay below the feet as today. The above or below choice is a field in `data/dungeon/fight_layout.tres`. In the flat row fallback every badge stays exactly as today. The per-frame sliding rule for badges is FR-22.
- FR-9: An enemy spawned mid fight takes the first free place (front before back, a rear place is never directly behind a standing front enemy) and nobody already standing moves.
- FR-10: In the flat row fallback the camera is exactly today's for the whole fight (no home shot, no push-ins). Kicks still play there (slice 3).
- FR-11: The fight camera helper (`FightCameraRig`) is separate from the shared follow camera. The follow camera only gains what the helper needs: glides of position, rotation and field of view, and framing maths that take a rotation and field of view as arguments.
- FR-12: Every exit from a fight (won, lost, abandoned from the pause menu, resumed from a save, combat scene failing to start) resets camera rotation and field of view, the facing and any hop state. In instant mode, with a time of 0 and in headless runs every glide and hop is immediate.
- FR-13: A fit report lists, for every room of the map, the abyss edge room and the prologue room, which variant each enemy group gets from the south and from the spawn.
- FR-14: Every new tunable is in a designer resource, never a literal.

Slice 2 (card flights):

- [x] FR-15: Every card that fires (replays included) flies from its place in the sequence column to where it acts, drawn in the combat scene's own 2D layer, aimed at the actor's screen position read from the stage every frame.
- [x] FR-16: One flight per card by its kind: Attack streaks to the enemy it hits (Sweep: one copy per living enemy) and bursts on impact, Defense flies to the witch and the ward blooms on landing, Utility loops above the party and dissolves. Each has a two colour trail and burst.
- [x] FR-17: The card just played gets a bigger flight than replays of earlier cards; the sequence tier scales both. The card replaces Obi's star bolt and sparkle spiral; Obi keeps his body language and the tier escalation.

Slice 3 (enemy turns and the option):

- [x] FR-18: On each acting enemy the camera pushes in from the home shot, the enemy lunges toward the camera, and hits kick the camera by the damage dealt (a lighter clank when fully blocked). Non attacking actions get a smaller push-in and no kick. A full enemy turn is at most about 0.25 s longer per acting enemy at speed x1; x2 and x4 scale everything; instant shows none of it.
- [x] FR-19: A two state setting "Disable camera movements", off by default, under a Graphics heading. On means the depth formation and the still home shot, no push-ins, no kicks. It never affects card flights or hops. It is stored in `user://settings.cfg` through a thin settings autoload, with a Settings entry in the game menu, and has its own ADR.

Slice 4 (dressing):

- [x] FR-20: Every enemy group not in the fight fades for the fight; props and gathering spots fade only when they block the view.
- [x] FR-21: A simple abyss backdrop (dark fog colour) so the low camera never sees empty void.
- [x] FR-22: The per frame badge sliding rule for enemy badges above heads, and a short ease toward the party on victory before the camera is released.

## Non-Goals

- Dodge, parry or any timing input. Any change to combat rules, cards, enemies or balance.
- Final art and character animations (actors stay placeholder blocks); a real back view art comes later through the same facing flag.
- Changes to the card UI layout.
- Per card bespoke animations.
- The shop front and bakery cameras, and the editor preview cameras (they stay follow only).
- Turning the camera to suit a room, or a compressed formation variant.
- A "Reduced" camera motion level.

## Success Metrics

- A fight in an open room starts with the party seen from behind, every enemy visible further away in two rows, and the camera still while the player chooses cards.
- The fit report shows how many enemy groups fall back to the flat row; the owner reads it to decide whether tight rooms need a layout pass.
- A fight that falls back plays exactly as today.
- No fight is ever blocked by the layout, and every exit leaves the follow camera and the actors in their normal state (`test_no_soft_lock` and the playthrough tests pass).
- The fast and full test suites pass before each merge.

## Open Questions

- The sign and size of the home shot's sideways offset need a screenshot check (set `side_offset` to 0 for a centred shot).
- The top margin of the free screen area must hold enemy badges above heads; it may need widening.
- Rooms were built for the top down tilt; some may need a look after slice 1 (slice 4's backdrop and faded props cover the worst).
- A back row spawn may sit above the framed area until the home shot includes spare places.
