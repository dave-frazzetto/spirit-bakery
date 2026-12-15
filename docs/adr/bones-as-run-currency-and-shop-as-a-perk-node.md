---
type: Architecture Decision Record
title: Bones as run currency and the shop as a perk node
description: Bones live in RunState (lost when the run ends); the shop is MapNodeData.Kind.SHOP, a never-spent perk room whose overlay runs node-free ShopSession rules with prices in ShopSettings; a BoneBurst overlay animates the payout.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-02T18:01:20Z
status: stable
lifecycle: accepted
deciders: []
---

# Bones as run currency and the shop as a perk node

## Status

Accepted

## Context

PRD `bone-shop` adds bones, earned per defeated enemy, and a shop before the final room where bones buy and remove cards. The run already has one host (`DungeonRun`) that owns `RunState` and runs perk overlays (`dungeonrun-host-owns-the-run-state-for-the-whole-run`), and substance already shows how a won fight pays out (`substance-as-a-non-spoiling-ingredient-and-rewards-by-tier`).

## Decision

> Amended 2026-12-15 (ADR `promised-features-are-hidden-in-combat-rooms-at-a-featurespot-from-the-node-kind`): the shop node is no longer a room of its own with a visible `Centrepiece`; the blind spirit is placed hidden at a `FeatureSpot` in a combat room. The kind, `ShopSession` and `ShopSettings` are unchanged.

- Bones live in `RunState` (`bones`, `bones_gained`, `add_bones`, `spend_bones`), not in `GameState`: they are a dungeon currency and are lost when the run ends. The yield is `DungeonSettings.bones_per_enemy` times the encounter's enemy count (`RunState.bones_for_encounter`).
- The shop is `MapNodeData.Kind.SHOP`, appended to the enum so existing data keeps its values. It is a perk node: a room from `DungeonRoomCatalog.shop_room` with a `Centrepiece` (the blind spirit) whose use opens `ShopScene` (a `PerkScene`) in the host's perk slot. Unlike the other perks it never marks itself used, so the centrepiece stays usable.
- Rules are node-free in `ShopSession` (stock, prices, buy, escalating removal), tunables in `ShopSettings` (`data/dungeon/shop_settings.tres`). The stock is drawn once per shop node with `RewardGenerator` on a duplicated pool (offer size and rare chance from `ShopSettings`) and stored in `RunState.shop_stocks`, so reopening shows the same shelf and the shared pool is never changed.
- The payout juice is a separate `BoneBurst` overlay (top of the host's UI layer) that flies bone icons from the enemies' screen positions (`RoomWorld.screen_points_of`) to the HUD counter and emits `bone_landed`; the HUD holds back in-flight bones and counts them up as they land. The chime is a generated WAV (`tools/sfx/generate_bone_sfx.py`) whose pitch rises per bone. The reward offer waits for the burst; in instant mode (tests) every bone lands at once, silently.

Rejected: a routed `shop` scene id. It would need the run to travel in payloads again, which the host ADR removed, and the perk overlay already gives the shop the run, the slot and the leave flow.

## Consequences

- Adding a shop to another map is a marker with `kind = SHOP`; adding wares other than cards needs new `ShopSession` rules.
- Bones never reach the bakery; a bakery shop later would need a persistent currency and a new decision.
- Tests that walk paths use `PlaythroughTest.act_for(SHOP)`, and the soft-lock bot shops at random.
