---
type: Architecture Decision Record
title: Tall grass grows in patches in the sunken forest and hides only the witch
description: In the sunken forest only, patches of grass about 70% of the witch's height cover her up to her hat; they are placed by a node-free seeded rule well clear of everything that must stay in sight, more so on the camera's side, have no collision, do not hide her from enemies and leave in fights. In about half of the rooms one unseen ingredient lies in the grass, rolled from the run's seed and picked up by walking onto it.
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
- **Room between the plants:** about 1.9 in a square metre, so each one reads as a plant (owner's choice, amended 2027-01-01,
  Trello #185: half of the 4 before, and half the low tufts round a patch). The first version had 12 and looked like spines.
- **Still until touched** (added 2027-01-01, owner). No grass sways by itself, tall or low, in any biome: it sways and bends only
  within `push_radius` of the witch. `ClusterField` does nothing while she stands still.
- **Patches, not sprinkling:** a few ovals in loose rows with low grass round them, by the size of the floor.
- **It hides only the witch** and one hidden ingredient (below). Patches keep clear of enemies' posts, gathering spots, doors, the
  well, features, finds and props, and farther on the camera's side, where the blades would stand in front. A place
  where too much of a patch would be cut away is not used.
- **No hiding place.** It has no collision and enemies see her in it as before. It is gone for the length of a fight.
- **The hidden ingredient** (added 2026-12-30, owner's choice). In about half of the rooms with tall grass one unit of one ingredient
  lies in a patch, at most one a room. Nothing shows it: no star, drawing or prompt. The witch picks it up by walking onto it, with a
  rustle, and its icon flies to the bag. Nothing to press, so touch mode needs nothing. Whether, where and which are rolled from the
  run's own seed, the rarity by the room's depth. It lies well inside a patch, reachable, and off the shortest ways to the doors. It
  comes on top of the room's total of `one-press-gives-one-ingredient-and-a-room-s-spots-share-its-total`. The saved room holds one optional flag
  once it is taken, so `SAVE_VERSION` stays.
- **The room answers for its patches:** `RoomWorld.get_tall_grass()`, the same every time the room is built.

## Consequences

- With half the plants a patch covers about 45% of the witch's body on average instead of about 70%, and about a quarter of the places
  in it cover almost none of it (estimated from the drawings). Other row and blade spacings at the same density change that by a few percent only.
- A room of the forest has 6 to 8 patches (the edge 2, the prologue none) and up to about 120 blades in 4 draw calls. Patches overlap
  themselves on the screen, so a phone paints those pixels several times; the blades nearest the camera are drawn first to save some of it.
- Obi and a roaming enemy can pass through a patch and are covered for that moment (the owner is fine with it).
- The places come from the floor's shape, not from the run: what is hidden in a patch must be rolled from the run's seed.
- A room whose patches all lie on the ways to the doors hides nothing, whatever the roll.
- Rejected for the hidden ingredient: a small drawing on the ground (the plants stand far enough apart to show it, and the owner wants no
  hint), and a gathering spot without a drawing (it would bring presses, a prompt, a star and collision).
- Rejected: raising the 12 px limit (tall blades beside walls everywhere, and in every biome), and drawing the witch
  see-through or on top (being covered is the point).
