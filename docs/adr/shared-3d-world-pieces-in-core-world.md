---
type: Architecture Decision Record
title: Shared 3D world pieces in core world
description: Generic 2.5D room pieces (witch, Obi, follow camera, billboards, painter, walls, ground, layers) move from features/dungeon/world to core/world so the shop front can reuse them.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-08T13:37:06Z
status: stable
lifecycle: accepted
deciders: []
---

# Shared 3D world pieces in core world

## Status

Accepted

## Context

The shop front (PRD `bakery-day-loop`) is a walkable 2.5D room like the dungeon rooms. The witch, Obi, the follow
camera and the placeholder billboards live in `features/dungeon/world/`, and a feature must not load another feature's
scenes. Copying them into the shop front would make two versions drift apart.

## Decision

Move the generic, dungeon-agnostic world pieces to `core/world/`: `WorldWitch`, `WorldObi`, `FollowCamera`,
`PlaceholderBillboard`, `PlaceholderPainter`, `WallBlock`, `GroundPatch` and `WorldLayers` (scripts and scenes). The
dungeon uses them from there unchanged. Dungeon-specific pieces (`RoomWorld`, enemies, combat stage, gathering spots,
doors, pentagram, centrepieces, room layouts) stay in the dungeon. The shop front builds its own small room scene from
the shared pieces plus its own props.

## Consequences

- Both rooms walk, look and move the same; a fix to the witch or camera applies to both.
- Changes to `core/world` now affect two features and need care.
- A pure move: behaviour of the dungeon must stay identical (its tests and playthroughs cover it).
