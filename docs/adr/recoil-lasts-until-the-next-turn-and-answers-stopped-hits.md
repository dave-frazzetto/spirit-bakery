---
type: Architecture Decision Record
title: Recoil lasts until the next turn and answers stopped hits
description: 'Recoil is a witch status, at most 6, that lasts until her next turn: an enemy whose hit is stopped, even partly, by block or shield takes the stacks as a plain hit. StatusEffect gains max_stacks and until_next_turn.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-17T15:17:26Z
status: stable
lifecycle: accepted
deciders: []
---

# Recoil lasts until the next turn and answers stopped hits

## Status

Accepted. Amends [statuses-last-until-the-end-of-their-owner-s-turn-and-stack](statuses-last-until-the-end-of-their-owner-s-turn-and-stack.md): a status may last until the start of its owner's next turn.
Amended 2027-01-01 (Trello #195): what counts as a hit stopped last turn, and Recoil makes a card a defense card.

## Context

The Glacier build (PRD `card-archetypes`) wins by outlasting: block and shields must also hurt. Every status ends with its owner's turn, so one gained on the witch's turn would be gone before any enemy attacks.

## Decision

- Recoil N: an enemy whose hit is stopped, even partly, by the witch's block or a shield charge takes N damage. It works per hit, at most 6 stacks.
- The damage is a plain hit: none of the witch's bonuses or Weak, the enemy's own block and shield charges apply, and it never causes another Recoil. An attacker it defeats stops its action.
- `StatusEffect` gains `max_stacks` (0 = no limit) and `until_next_turn` (expires where block clears). Only Recoil uses them.
- The engine counts the enemy hits stopped, even partly, by block or a shield charge (`hits_stopped`) for Snow Angel and
  Payback Pillow ("per hit your block stopped last turn"). The count starts again when the witch's turn ends and runs until
  she ends the next one: the enemy turn, plus what an enemy defeated in her turn still did to her.
- Recoil protects (`RecoilEffect.protects`): a card that gives it is a defense card, also without block.

## Consequences

- Block and shield rules are unchanged.
- Recoil beats crowds and multi-hit enemies, and does nothing against Poison or enemies that do not attack.
- Alternative rejected: giving every status a duration, which brings back the per-status timers that ADR removed.
