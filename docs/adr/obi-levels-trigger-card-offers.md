---
type: Architecture Decision Record
title: Obi levels trigger card offers
description: Bones earned in a run are Obi's EXP; each level gained (geometric costs from DungeonSettings) gives one depth-rarity 3-card offer after the bones land; fights no longer offer cards directly.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-14T13:36:11Z
status: stable
lifecycle: accepted
deciders: []
---

# Obi levels trigger card offers

## Status

Accepted. Supersedes the trigger part of `reward-rarity-by-map-depth-for-every-fight-and-the-shop` (its rarity rule
stays).

## Context

Every won fight offered three cards, so deck growth was tied to the number of fights, and bones (earned per enemy) were
only a shop currency. The owner wants a visible progression inside a run: Obi grows as the witch defeats enemies, and
cards come from that growth.

## Decision

- Obi's EXP is `RunState.bones_gained` (bones earned this run; spending never lowers it). The level is a pure function
  of it, in the node-free `ObiLevel` (`features/dungeon/logic/`): level 0 at the start, level `k` costs
  `ceil(first_level_enemies * bones_per_enemy * level_growth^(k-1))` bones (at least 1), thresholds are the running sums
  (5, 13, 26, 47, 80, 133... with the shipped 1 / 5 / 1.6). Uncapped. Tunables in `DungeonSettings`.
- Won fights no longer offer cards. Once a fight's bones have landed, each level gained gives one 3-card offer
  (`RewardGenerator.generate_offer(node.level, rng)`: rarity by the current node's depth, as before), shown one after
  another, each skippable; the camera is released once, after the last. `RunState.levels_offered` counts the levels
  already rewarded, so debug grants (`+10 bones`, `+1 level` through `LiveRunControl`) open their offers at the next
  safe moment (resuming play while exploring).
- The level dies with the run; the prologue has no bones and no level.
- The route sim follows the same rule (bones per enemy, one offer per level gained).

## Consequences

- Fewer offers early (one per level, levels get dearer), more cards for fights with many enemies; balance needs a new
  route sim pass (owner's call, not done here).
- The HUD shows Obi's level (ankh + EXP bar), bones fly into it.
- `CombatRunSim` (the older fixed-fight sim) still offers per fight.
