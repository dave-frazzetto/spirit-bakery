---
type: Architecture Decision Record
title: The bakery is a walkable room
description: 'The bakery is a walkable 2.5D room like the shop front: world spots with prompts and a touch interact button, panels as overlays, spots and doors promoted to core/world'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-19T20:40:02Z
status: stable
lifecycle: accepted
deciders: []
---

# The bakery is a walkable room

## Status

Accepted

## Context

The bakery was a 2D Control kitchen of clickable `KitchenSpot`s, while the shop front and the dungeon are walkable 2.5D rooms.

## Decision

The bakery is a small walkable 2.5D room built like the shop front from `core/world` pieces. The cauldron (the spell book), pantry, compost bin, shop door, Abyss door and the garden door are `WorldSpot`s / `WorldDoor`s with a reach, a floating prompt and, in touch mode, the interact button of `WorldControls`. The spot, door and controls were promoted from the shop front to `core/world` and `core/ui`; `KitchenSpot` is deleted. The panels become overlays on a CanvasLayer; the witch stands still and prompts hide while one is open. The host keeps its public calls and gains `set_cauldron_hint(on)`, a soft pulsing glow for a later slice. She appears at the door she came from.

## Consequences

One interaction idiom in every room.

The room follows the game's 2.5D rule: the world (floor, walls, timbers, doors) is 3D, everything standing in it is flat 2D art. Props are labelled `PlaceholderBillboard`s until art arrives, never modelled meshes; the cauldron is the animated 2D `Cauldron` drawn live into a viewport and shown on a billboard. It looks like a witch's hut: wooden boards and beams.
