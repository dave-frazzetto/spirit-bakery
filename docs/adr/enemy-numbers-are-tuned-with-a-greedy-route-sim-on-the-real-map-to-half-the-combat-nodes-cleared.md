---
type: Architecture Decision Record
title: Enemy numbers are tuned with a greedy route sim on the real map to half the combat nodes cleared
description: 'FR-34: RouteSim plays full runs on abyss_map.tscn (door-bound guards, campfire, Obi''s Heart only, depth rewards, rarest and random picks on identical routes); target median share 50% with mean 45-55%; only enemy HP and action numbers change'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-13T15:46:56Z
status: deprecated
lifecycle: superseded
superseded_by: dungeon-balance-targets-a-first-boss-win-around-day-6
deciders: []
---

# Enemy numbers are tuned with a greedy route sim on the real map to half the combat nodes cleared

## Status

Superseded by `dungeon-balance-targets-a-first-boss-win-around-day-6`

## Context

Slice 3 shipped the archetype roster with placeholder numbers. The old sims (`combat_run_sim`) play fixed 3-fight paths, not the real map, so they cannot say how much of the dungeon a first run clears. PRD `dreams-card-pool` FR-34 asks for about half.

## Decision

> Amended 2026-12-15 (ADR `promised-features-are-hidden-in-combat-rooms-at-a-featurespot-from-the-node-kind`): every room is a fight room (`MapNodeData.has_fights()` true), so the yardstick counts every room on a route, not only the combat nodes. No number is retuned in this slice; the 50% target is re-measured and retuned by the owner.

`RouteSim` (`tests/support/route_sim.gd`, node-free, CLI `tests/support/run_route_sim.gd`) plays full runs on `data/dungeon/abyss_map.tscn` and the room catalog: a seeded random route per run, door-bound guards, room-default encounters read from the room scenes' SceneState, the boss, campfire heals as the real campfire, cauldron / altar / shop skipped, optional fights off by default (`optional=` takes a share of them). The witch has the starter deck and the max health of `data/new_game.tres`, carried between fights; Obi's Heart is the only lit star (sacrifice unlocked through `FamiliarModifiers` / `WitchPassives`, as in the game). One `RewardGenerator` offer follows each won fight at the node's level; the pick is the rarest offered (ties random), with a second pass of random picks on identical routes. The bot is GREEDY, not STRONG, for speed (200 runs in about 2.5 minutes for both passes).

Metric: per run, cleared combat nodes / combat nodes on its route (boss included, 4 per route on this map, so shares are 0 / 25 / 50 / 75 / 100%). Target: median 50% for the rarest pick, mean within 45-55%. Only enemy HP and enemy action numbers were tuned (damage, block, status stacks, shield charges, heal, poison); no card, deck, setting, map or encounter composition changed, and the action-loop rule and the level ramp were kept.

Result (200 runs, optional fights off):

| Run | Rarest median / mean / boss win | Random median / mean / boss win |
| --- | --- | --- |
| Before, seeds 1-200 | 75.0% / 63.1% / 0.0% | 75.0% / 63.2% / 0.0% |
| After, seeds 1-200 | 50.0% / 51.5% / 0.0% | 50.0% / 51.7% / 0.0% |
| After, seeds 1001-1200 | 50.0% / 51.2% / 0.0% | 50.0% / 51.2% / 0.0% |

The per-encounter table and every number change are in `features/combat/README.md` ("Slice 4 tuning").

Simplifications: no shop, altar or cauldron effects, optional fights off, greedy bot, one route chosen up front. The CLI loads `RouteSim` at runtime because a `-s` script is compiled before the autoloads exist; naming `RouteSim` in it fails to compile (`GameState` not found) and silently plays runs without Obi's Heart.

## Consequences

- Re-run the route sim after any change to cards, enemies, encounters, the map or the settings; the numbers are a yardstick, not asserted by tests (one smoke test only).
- The boss and the level 5 guard are walls for the greedy reference player (0% in the route sim; no simulated first run beats the boss). With 4 combat nodes per route the median is held at 50% by near-certain L1-L2 wins followed by L3 or L5, so it barely reacts to changes in L1-L3: read the per-encounter win rates too. Softening the walls with enemy numbers alone was probed and rejected (it guts the Tank and Shielded archetypes); it is an open owner decision (SDD 6 decision 36), to revisit with stronger player tools or a stronger reference bot.
- The greedy bot is a stand-in for a first-time player; a stronger player will clear more.
