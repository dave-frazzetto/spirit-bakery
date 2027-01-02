---
type: Architecture Decision Record
title: The boss is summoned by pressing the pentagram
description: The final arena is empty and silent and its pentagram looks like the way home; pressing it the first time summons the boss out of a dark circle, in the state of the room only, never in the save; he fights floating where he rose, and the same press goes home once he is beaten
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-31T08:31:01Z
status: stable
lifecycle: accepted
deciders: []
---

# The boss is summoned by pressing the pentagram

## Status

Accepted

## Context

The final arena showed its boss from afar: he stood in front of the red pentagram, and walking into him started the fight like any
other. The owner wants a surprise: at first nothing is there and it is still silent; when the witch uses the pentagram to go
home, a dark circle appears under it, the Abyss Devourer floats up out of it, the screen shakes, and the fight and his
music start.

## Decision

- **The pentagram is one thing with one press.** It is yellow with its star and asks "E: go home" (a button in touch mode) before the
  summon and after the win. The first press is the trap, the second goes home. It is never stepped on any more: a trap she walks into by
  accident is no choice, and usable things are pressed everywhere else. In between it is dark red, starless, and does nothing.
  The small pentagrams of the rooms before (ADR `a-small-pentagram-at-the-entrance-of-rooms-2-to-6-takes-the-witch-home`) really lead home and ask
  first; the boss room has none at its entrance.
- **Summoned or not is a rule of the room, not of the scene.** `RoomRules.hide_boss` marks him as waiting: alive, not beaten (so
  `is_pentagram_open()` and `RoomWorld.is_boss_beaten()` stay false and the music rules hold), and never picked for a fight.
  He is in the room from the start, hidden like an ambush, so the checks, the debug menu and the plan still find him.
- **Nothing is saved.** Saves are room level: before or during the summon she comes back at the entrance and nobody is summoned; a
  saved fight goes on with him there, without the scene. The scene plays every time, there is no skip.
- **He fights where he rose.** The fight formation is laid round him (`FightPlanRequest.enemy_stays_at`), the pentagram is no
  obstacle for him, and the witch and Obi hop to their fight places while the circle opens, so nobody moves when the fight begins.
- **The rise works for any drawing.** His sprite starts below the ground and floats up; the ground, which is solid to the eye, hides the rest.
  Rejected: a clip shader, which every future drawing and its outline and flash would have to know.
- **The dark comes with him.** No dark before the summon; the red growths stay, they are the place's. Nothing of the
  parasite lies under the pentagram: the mass that lay under him is gone, the ring farther out stays.
- **He never lands** (owner's choice, 2027-01-01). He rises slowly (3.4 s) until he floats about 3 m above the floor, and stays up there with a
  slow bob for the whole fight, a resumed one too; beaten, he falls as he fades. The actor itself is raised
  (`WorldEnemy.set_floating`), so badges, aim, hits, casts and the camera follow him with no rule of their own; only his shadow, his
  solid body and whoever spawns beside him stay on the floor. Rejected: lifting only the drawing, which every one of those would have to know.
- **The formation does not push him away.** With the camera farther back the badges need more room: round an enemy who stays
  put the formation widens only side by side, never in depth, and a widening that would move him is dropped.
- **The camera shakes, never the UI** (`FightCameraRig.kick`). He screams and his music starts with the shake; the fight opens after it.
  The scream is a placeholder from `tools/sfx/generate_boss_sfx.py`, on the SFX bus.
- All times, the height, the bob, the shake, the scream and the circle's frames are in `data/dungeon/boss_summon.tres` (`BossSummonSettings`).

## Consequences

- A test or probe that wants the boss's fight uses `RoomWorld.use_pentagram()`; `trigger_encounter(boss)` does nothing while he waits.
- "Remove all enemies" of the debug menu beats a waiting boss too: the pentagram then leads home at once.
- A boss section must place the boss on its pentagram (checked by `test_section_library`), with room for the fight round it.
- A new boss drawing needs nothing for the summon but its lowest pixels on the bottom row.
- To show all of him up there the fight camera stands farther back: he and the witch look about a third smaller than when he stood on
  the floor. `float_height` is the one number to lower if that is too small.
