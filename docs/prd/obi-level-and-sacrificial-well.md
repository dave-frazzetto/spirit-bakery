---
type: Product Requirements Document
title: Obi level and sacrificial well
description: Obi levels up from bones earned (one card offer per level, HUD EXP bar) and sacrificial wells heal the witch for bones once each.
tags: []
decisions:
  - obi-levels-trigger-card-offers
generated:
  by: arkouda/0.8.0
  at: 2026-12-14T13:36:11Z
status: stable
lifecycle: approved
owner: []
---

# Obi level and sacrificial well

## Status

Approved

## Problem

Inside a run nothing grows but the deck, every fight hands out cards, and bones only matter at the shop. Health can only
come back at campfires.

## Requirements

- FR-1 Bones earned this run are Obi's EXP; the level follows `ObiLevel` (geometric costs, tunables in
  `DungeonSettings`), uncapped, reset with the run, absent in the prologue.
- FR-2 Fights give no card offers. After a won fight, once the bones landed, one skippable 3-card offer (rarity by node
  depth) per level gained, one after another.
- FR-3 HUD top-left: heart + red HP bar with "cur / max" inside; ankh + purple EXP bar with "Lv N" inside, filling toward
  the next level. Bones fly into the ankh and fill the bar as they land; a level-up flashes the bar and pops
  "Level up!" before the offer, which is revealed through the crystal ball (PRD `level-up-crystal-ball-reveal`).
- FR-4 Sacrificial wells on n1_combat, n2_combat, n4b_combat and n6_final (`MapNodeData.well_spot` replaces a
  gathering spot behind the section's optional fight). Interact verb "Approach".
- FR-5 Approaching plays `well_approached` ("Bones... feed me bones, Witch."), then "Feed N bones" / "Leave". Price
  8 + 4 per well fed earlier in the run (`WellSettings`); heal `heal_amount_for(max, 0.15)`, at least 1; never said.
- FR-6 Cannot afford: Feed greyed out and a mocking line. Full HP: Feed spends nothing, "I take no charity, Witch.".
  Fed: a thanks line, bones spent (EXP unchanged), red drops fly to the HP bar and fill it drop by drop, the well goes
  dark for good; approaching again gives a "spent" line.
- FR-7 Debug menu Dungeon tab: "+10 bones" and "+1 Obi level" on the live run; their offers open on resume.

## Non-Goals

Rebalancing (no route sim run), a level cap, level-based passives, well art.

## Success Metrics

A run shows Obi levelling and every level ends in an offer; a well can be fed once per run at the listed price.
