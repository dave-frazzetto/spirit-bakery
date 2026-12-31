---
type: Architecture Decision Record
title: Rarity pity is tuned so early fights feed a first rare in room 3 or 4 and enemies are retuned for the reserve meter
description: 'Final balance pass: reward_pool.tres bases 0.25 / 0.08, pity steps 0.10 / 0.12, rare ceilings 0, 0, 0.55, 0.55, 0.6; Shell Beetle 1 shield and Pinch 7, Hex Moth Shroud Frail 1, Stone Husk 36 HP, boss 64 HP, Shell Wall and Hex Circle dens trimmed to three enemies, Kindly Glow heals 2 per rank'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-25T01:40:46Z
status: stable
lifecycle: accepted
deciders: []
---

# Rarity pity is tuned so early fights feed a first rare in room 3 or 4 and enemies are retuned for the reserve meter

## Status

Accepted

## Context

The 2026-12-24 batch changed the combat baseline without retuning (owner decision: all sims in one final PR): a 10-card
starter deck, staggered identical enemies, the Moonlight reserve meter (cap 10, locking, a break keeps the free
Moonlight), and the rarity pity of ADR `reward-rarity-is-a-base-plus-two-pity-counters-clamped-by-a-per-room-ceiling`
with placeholder numbers. Measured on that data (route sim, 100 runs a day): day 1 cleared 46.7% of the combat nodes, the
boss fell in 9% of day-6 and 21% of day-7 runs (target of ADR `dungeon-balance-targets-a-first-boss-win-around-day-6`:
about half, a third, half). Two miniboss dens (Shell Wall, Hex Circle) were walls once their duplicate enemies
staggered. With the placeholder pity, 71% of day-1 runs never saw a rare, and how many fights a run played in rooms 1-2
did not change when its first rare came. Cards are not retuned here.

## Decision

- Rarity (`data/dungeon/reward_pool.tres`): uncommon base 0.25, step 0.10, ceilings 0 / 0.3 / 0.45 / 0.5 / 0.55; rare base
  0.08, step 0.12, ceilings 0 / 0 / 0.55 / 0.55 / 0.6. Rooms 1-2 never show a rare, so the rare counter equals the
  level-up offers before room 3, and the steep step turns early fights (bones, Obi levels, offers) into the room-3 chance.
  The bases stay above zero for the bone shop, which rolls them without pity.
- Enemies, measured with the route sim, never cards: Shell Beetle 1 shield charge (was 2) and Pinch 7 (8); Hex Moth's
  Shroud Frail 1 (2); Stone Husk 36 HP (40); the boss (Abyss Devourer, `abyss_devourer.tres`) 64 HP (70). The Shell Wall den
  drops its Lantern Wisp and the Hex Circle den its Shell Beetle (three enemies each, their duplicate pair kept).
- Obi's Kindly Glow heals 2 per rank after a won fight (was 1): progression stays in the stars, day 1 is untouched.
- The sims report what this needs: the combat sim prints the bots' Moonlight use (lit / unlit spenders, breaks that free
  locked Moonlight, cards per turn), the route sim the offers and rarities per room and the first uncommon / rare.
- Card Lab: the chance to pay walks the turn's chains with a break keeping the meter, weighted by the measured cards per
  turn; a Moon-phase link costs 0.85 a Moonlight (amendment in ADR `card-lab-score-is-a-formula-over-the-card-s-own-text`).

Measured after (100 runs a day, `docs/balance/combat.md`): day 1 49.9% of combat nodes; boss win 0 / 0 / 0 / 1 / 9 / 32 /
39 / 41% on days 1-8. First rare in room 3 or 4 in 75-86% of runs (day 1-6); on day 4 a run that plays every optional
fight sees its first rare in room 3 in 82% of runs, one that skips them in 20% (48% in room 4, 28% never).

## Consequences

- Day 7 (39%) stays under "about half" and day 5 (9%) slightly over "about 5%": day 7 differs from day 6 by one rank of
  Warm Wick in `data/balance/day_progress.tres`, so the remaining gap is an economy question (which stars the Obols buy
  by day 7), not an enemy one. Re-measure after the economy pass.
- More rares reach the deck (about 1 a run on day 1, 2 on day 6, against 0.3 and 1 before); cheap spenders now score
  high on the Card Lab page, a question for card design.
- A den pays 5 bones fewer for the trimmed line-ups. Shell Wall stays the hardest den (about a third won at 55 HP).
- Re-run `run_route_sim.gd day=1..8` and the rarity A/B (`optional=0` against `optional=1`) after any change to enemies,
  stars, Obi's level costs or the reward pool.
