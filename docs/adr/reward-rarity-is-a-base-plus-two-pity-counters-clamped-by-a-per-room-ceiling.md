---
type: Architecture Decision Record
title: Reward rarity is a base plus two pity counters clamped by a per-room ceiling
description: Each level-up offer slot rolls uncommon and rare as a base chance plus a step per settled offer in a row without that rarity (two counters saved in the run), clamped by a per-map-level ceiling table in RewardPool (room 1 commons only, room 2 no rare); the bone shop uses no pity; rerolls, the miniboss pick and the forced Moonlight offer never move the counters
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-24T21:05:15Z
status: stable
lifecycle: accepted
deciders: []
---

# Reward rarity is a base plus two pity counters clamped by a per-room ceiling

## Status

Accepted

## Context

Trello "Card reward rarity: pity counter with a depth ceiling". The first two map levels were common only
(`RewardPool.common_only_levels`) and rarity then ramped with depth (`uncommon_per_level` / `rare_per_level`, capped).
The best play was to skip the early encounters and rush deeper for better cards, so the first rooms felt dead. The card
asks for a pity counter that charges from the first room, depth as a ceiling rather than a starting point, Obi's level
kept out of rarity, and caps by room: room 1 no uncommon or rare, room 2 uncommons capped and no rare, rares from room 3.

Cards are offered once per Obi level gained (ADR `obi-levels-trigger-card-offers`), not per fight; Keen Eye can reroll
an offer, a miniboss pays an all-rare pick, the first offer of a run can be the forced Moonlight offer, and the bone
shop draws its stock with the same generator.

## Decision

- `RewardPool` drops `common_only_levels`, `uncommon_per_level`, `uncommon_cap`, `rare_per_level`, `rare_cap` and holds
  `uncommon_base`, `uncommon_pity_step`, `rare_base`, `rare_pity_step` and two ceiling tables by map level,
  `uncommon_ceiling_by_level` and `rare_ceiling_by_level` (entry 0 = level 1, the last entry holds for every deeper
  level, empty = never). "Room" is `MapNodeData.level`.
- Two independent counters, `RarityPity` (node-free, `features/dungeon/logic/`) on `RunState.rarity_pity`:
  `uncommon` counts settled offers in a row with no uncommon-or-better card, `rare` those with no rare. An uncommon or
  a rare resets `uncommon`; only a rare resets `rare`.
- `RewardGenerator.rarity_chances(level, pity)`: rare = min(rare ceiling, rare base + step x rare pity); uncommon =
  min(uncommon ceiling, uncommon base + step x uncommon pity), then at most 1 - rare. The ceiling always clamps, but the
  counters keep growing while clamped, so the first room whose ceiling opens is boosted. Every slot of the offer uses the
  same chances. Obi's level never enters it.
- Only the offer the player finally took or skipped is recorded (`DungeonRun._mark_offered` ->
  `RunState.mark_level_offered(offer)`), never at generation: a Keen Eye reroll, a save and resume mid-offer, the bone
  shop stock (rolled with no pity), the miniboss rare pick and the forced Moonlight first offer never move the counters.
  A debug-forced offer (Force rarities) is a settled offer and counts.
- The counters are saved in the run (`uncommon_pity`, `rare_pity` in `RunState.to_dict`); a run saved before them loads
  with both at 0, so no `SAVE_VERSION` bump. A new run starts at 0.
- Numbers are placeholders; the final balancing PR tunes them with the route sim (which carries the counters).

> Amended 2026-12-25 by ADR `rarity-pity-is-tuned-so-early-fights-feed-a-first-rare-in-room-3-or-4-and-enemies-are-retuned-for-the-reserve-meter`:
> the placeholder numbers are replaced by tuned ones (uncommon 0.25 + 0.10, rare 0.08 + 0.12, rare ceilings 0 / 0 / 0.55 /
> 0.55 / 0.6), measured in `docs/balance/combat.md`.

## Consequences

- Early fights matter: their level-ups charge the pity, so the first room-3 offer is likelier to hold a rare.
- The bone shop now rolls the base chances under the room ceiling, lower than the old deep-level curve until tuned.
- With a high pity all slots of one offer share the raised chance, so several rares in one offer are possible; the sim
  should check rares per offer.
- Supersedes the depth curve of `reward-rarity-by-map-depth-for-every-fight-and-the-shop` (already superseded for the
  offer trigger) and the "levels up to 2 offer commons only" rule.
