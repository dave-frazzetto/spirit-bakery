---
type: Product Requirements Document
title: Bone shop
description: Bones are a per-run dungeon currency earned per defeated enemy (flying to a HUD counter with a rising chime); a shop node before the final room, run by a chained blind spirit, sells and removes cards for bones.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-02T18:01:20Z
status: stable
lifecycle: approved
owner: []
decisions:
  - promised-features-are-hidden-in-combat-rooms-at-a-featurespot-from-the-node-kind
  - bones-as-run-currency-and-shop-as-a-perk-node
---

# Bone shop

## Status

Approved

## Problem

The dungeon gives cards only as fight rewards and removes them only at the altar. The run has no currency, so the player cannot shape the deck on purpose before the boss, and winning fights has no running score to look forward to.

## Approach

Bones are a run currency: every enemy of a won encounter gives a tunable number of bones, which fly out of the vanished group to a HUD counter with a rising "dlin" per bone. A new map node, the shop, sits right before the final room: every node that led to the final room now leads to the shop, and the shop leads only to the final room. In the shop room a giant blind spirit, bandaged eyes, hangs on chains from the ceiling in a blood-soaked room; talking to it opens a shop where bones buy cards and pay for removing cards. All art and prices are placeholders.

## Requirements

> Amended 2026-12-15 (PRD `combat-rooms-with-hidden-features`): the shop node (FR-3) is no longer a perk room of its own: it keeps `Kind.SHOP` but is a large combat room, and the blind spirit is hidden at a `FeatureSpot`. `shop_room` stays in the catalog. FR-4 to FR-9 are unchanged.

- FR-1 A won fight gives `DungeonSettings.bones_per_enemy` bones for every enemy in its encounter; a lost fight gives none. Bones belong to the run (`RunState.bones`) and are lost when it ends; the summary lists the bones earned.
- FR-2 When the group vanishes, bone icons pop out of its screen position and fly to the ankh of Obi's EXP bar in the HUD (the bones earned are Obi's EXP, PRD `obi-level-and-sacrificial-well`). The bar fills as each bone lands, and each landing plays a short chime that rises in pitch, so more bones sound richer. Card offers come only from Obi's level-ups, after the bones land: one per level gained (ADR `obi-levels-trigger-card-offers`).
- FR-3 Map node kind `SHOP` with its own room (`shop_room`), overview colour and glyph. In the shipped map it sits between the last non-final nodes and the final node.
- FR-4 The shop room holds the blind spirit (bandaged eyes, hanging on chains), chains hanging from the ceiling and blood on the floor, as placeholder billboards.
  (Amended 2026-12-29, Trello #158: he is drawn. Bare head, blindfold, calm face, a torn beige cape that hides his arms; he floats just above the floor, held by eight chains that fan out from behind his shoulders up into the dark. No wrist chains, no floor chain, no ceiling.)
- FR-5 The spirit speaks of itself in the plural and says it is not a threat unless it needs to be. The prompt at it says "talk". Its greeting (`blind_spirit_shop` timeline, ending with what it trades) plays the first time a shop opens in a run; every later opening in that run, at any shop, plays only "…" (`blind_spirit_silent`). The shop panel opens with "…" too. (Amended 2026-12-29: the greeting was once per shop node.)
- FR-6 The shop sells a stock of cards drawn once per shop per run from the map's reward pool; each costs bones by rarity. Bought cards join the run deck and leave the shelf.
- FR-7 The shop removes a card from the run deck for bones; each removal costs more than the last; the deck never drops below its minimum size.
- FR-8 The shop is never used up: the witch can leave and talk to the spirit again during the visit.
- FR-9 Every number (bones per enemy, stock size, rare chance, prices, removal price and step, flight and sound tunables) is designer data or an export.

## Non-Goals

- Final art, audio and balance: prices and bone yields are placeholders.
- Bones outside the dungeon (bakery shop, carrying bones between runs).
- Other wares (potions, relics, healing) and restocking.

## Success Metrics

- Every path of the map can be walked through the shop to the final room (playthrough tests), and random play never soft-locks.
- Unit tests cover bones per encounter, spending, stock persistence, buy and removal rules without pinning designer numbers.
