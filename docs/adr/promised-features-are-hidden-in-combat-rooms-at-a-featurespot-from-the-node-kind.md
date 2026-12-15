---
type: Architecture Decision Record
title: Promised features are hidden in combat rooms at a FeatureSpot from the node kind
description: Perk nodes keep their kind but become combat rooms; the old centrepiece is placed hidden at the room's FeatureSpot, chosen from the node kind.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-15T20:45:48Z
status: stable
lifecycle: accepted
deciders: []
---

# Promised features are hidden in combat rooms at a FeatureSpot from the node kind

## Status

Accepted

## Context

The abyss map has perk nodes (campfire, cauldron, altar, shop) as small rooms with a visible centrepiece and one guard. The slice `combat-rooms-with-hidden-features` (PRD) makes every node after the edge a large combat room where the player must find the feature. Gate icons, saves, shop stock (`RunState.shop_stocks`), story beats and the overview map all read `MapNodeData.Kind`.

## Decision

- Perk nodes keep their kind (CAULDRON / CAMPFIRE / ALTAR / SHOP). The room is `MapNodeData.room`, a hand-built layout per node.
- The old centrepiece is placed at a `FeatureSpot` marker of the layout, hidden deep in the room; which centrepiece is built comes from the node kind, so no layout hand-places one.
- `MapNodeData.has_fights()` is true for every node, so run rules, sims, playthroughs and the soft-lock test treat every room as a fight room and then use its feature.
- The FR-34 route-sim yardstick counts every room on a route; no number is retuned in this slice.
- No `SAVE_VERSION` bump: the saved shape does not change; Continue restores the witch at the room spawn and a spent centrepiece greys out.

Rejected: a hand-placed `Centrepiece` node in each layout (every layout would repeat the kind-to-perk wiring and drift from the node kind); turning perk nodes into COMBAT nodes with a feature field (it breaks gate icons, shop stock keyed by node, story beats and saves, and needs a version bump).

## Consequences

- A layout for a feature room must provide a `FeatureSpot`; a check asserts every node except `n0_edge` sets its room.
- Sims and tests that skipped perk rooms now fight in them; the route-sim yardstick has more rooms per route and will read differently until the owner retunes.
- Kinds stay meaningful for icons and saves; a new perk kind needs a centrepiece builder, not new layouts.
