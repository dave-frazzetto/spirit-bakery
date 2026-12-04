---
type: Architecture Decision Record
title: Abyss edge start room and one-time Obi onboarding
description: The map opens with a one-off edge-of-the-abyss room (MapMarker.room overrides the room catalog) holding one mandatory guard fight; encounters may carry a once-per-game intro timeline, and the combat overlay plays Obi's sequence tip the first time two cards link (payload combat_sequence_tip).
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-03T08:22:47Z
status: stable
lifecycle: accepted
deciders: [owner]
---

# Abyss edge start room and one-time Obi onboarding

## Status

Accepted

## Context

The owner asked for a new first stop before the old start node: a small room at the edge of the abyss whose only
content is a mandatory fight while approaching the abyss entrance, with Obi's lines (a strange creature attacks, Obi has
never seen one, the witch can use his magic) and, the first time the player links two cards, Obi's short explanation of
sequences. That explanation is the only onboarding the game needs. Rooms were picked only by node kind
(`DungeonRoomCatalog`), encounters had no dialogue, and the combat scene never played dialogue.

## Decision

- `MapMarker.room` / `MapNodeData.room` (PackedScene, optional) overrides the catalog for one node, so one-off rooms are
  data, not a new node kind. `abyss_map.tscn` gains `n0_edge` (COMBAT, room `abyss_edge_room.tscn`) leading to
  `n1_combat`; the other columns moved right to fit the 7 levels in the map area.
- The fight is a GUARD (`role` 1, door slot 0) on the only door, so the existing guard rule makes it mandatory.
  New content: enemy `strange_creature` (20 HP, Skitter 3 / Lunge 5), encounter `abyss_edge`.
- `EncounterData.intro_timeline`: `DungeonRun` plays it after the camera frames the fight and before the banner, once
  per game (story flag `<timeline>_seen`, reset by a new game).
- `CombatScene` payload key `combat_sequence_tip` (default off): after the playback of a play that added an entry at
  index 1 or later (a link), if the fight is not over and the flag `first_sequence_seen` is not set, it sets the flag and
  awaits `obi_first_sequence` while input is still blocked. `DungeonRun` turns it on for every fight; standalone and
  test fights keep it off, so no test waits on Dialogic.

## Consequences

- Every run starts with the same easy fight (card reward, bones and substance as any guard). All later nodes are one
  level deeper, so guard rewards there are slightly more likely to be rare (`guard_rare_chance_per_level`).
- The tip can also fire in a later fight if the player never linked two cards at the edge.
- Tests that used "the start room" as a typical combat room now pick the first node using the catalog's combat room.
- Update (ADR `story-beats-selected-from-data-by-a-story-director`): the encounter intro and the sequence tip are now
  story beats (`data/story/obi_strange_creature.tres` on `fight_starting` with `encounter == abyss_edge`;
  `data/story/obi_first_sequence.tres` on `sequence_linked`, not in the prologue). `EncounterData.intro_timeline` and
  `combat_sequence_tip` are gone; the story flags `obi_strange_creature_seen` and `first_sequence_seen` are kept.
