---
type: Architecture Decision Record
title: Tall grass grows in patches in the sunken forest and hides only the witch
description: In the sunken forest only, thick patches of grass about 70% of the witch's height cover her up to her hat; they are placed by a node-free seeded rule well clear of everything that must stay in sight, more so on the camera's side, have no collision, do not hide her from enemies and leave in fights.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-30T17:05:03Z
status: stable
lifecycle: accepted
deciders: []
---

# Tall grass grows in patches in the sunken forest and hides only the witch

## Status

Accepted. Amends the clusters of `the-dungeon-look-is-one-biome-resource-per-depth-drawn-as-flat-unlit-cut-outs` (at most 12 px high).

## Context

The owner wants thicker groups of grass in the sunken forest that are fun to walk through, some of it tall enough to cover the
witch (Trello #156). Until now every cluster stayed below knee height so that it hides no enemy or ingredient, and a taller
drawing was dropped without a word.

## Decision

- **Height.** Blades of 25 to 26 px, about 70% of the witch as she stands in the room (about 36 px, her frame is shown 1.2
  times as large). Her hat always shows. The sunken forest only, the edge room included. Not in the
  prologue (owner's choice): a patch took a good part of its small platform (`RoomLayout.tall_grass` off).
- **A layer of its own** on the cluster system: `TallGrassSet` on the biome (empty = none), `TallGrassPlan` (node-free) and
  `ClusterField`, which draws it with the clusters' shader. Low clusters keep their 12 px limit and their places; a
  drawing over a limit is now left out with a warning.
- **Room between the plants:** about 4 in a square metre, so each one reads as a plant. The first version had 12 and
  looked like spines (owner's choice).
- **Patches, not sprinkling:** a few ovals in loose rows with thicker low grass round them, by the size of the floor.
- **It hides only the witch,** and later a hidden ingredient. Patches keep clear of enemies' posts, gathering spots, doors, the
  well, features, finds and props, and farther on the camera's side, where the blades would stand in front. A place
  where too much of a patch would be cut away is not used.
- **No hiding place.** It has no collision and enemies see her in it as before. It is gone for the length of a fight.
- **The room answers for its patches:** `RoomWorld.get_tall_grass()`, the same every time the room is built.

## Consequences

- A room of the forest has 6 to 8 patches (the edge 2, the prologue none) and up to about 230 blades in 4 draw calls. Patches overlap
  themselves on the screen, so a phone paints those pixels several times; the blades nearest the camera are drawn first to save some of it.
- Obi and a roaming enemy can pass through a patch and are covered for that moment (the owner is fine with it).
- The places come from the floor's shape, not from the run: what is hidden in a patch must be rolled from the run's seed.
- Rejected: raising the 12 px limit (tall blades beside walls everywhere, and in every biome), and drawing the witch
  see-through or on top (being covered is the point).
