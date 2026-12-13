---
type: Architecture Decision Record
title: 'Combat balance: bots, tuned enemy numbers and draw cap'
description: Starter deck vs abyss_trio tuned with a greedy look-ahead bot and a random bot; enemy HP and damage lowered from the SDD starting point; per-turn effect draw cap of 8.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T13:28:38Z
status: deprecated
lifecycle: superseded
superseded_by: combat-and-run-balance-strong-search-bot-sdd-closer-enemy-numbers
deciders: []
---

# Combat balance: bots, tuned enemy numbers and draw cap

## Status

The draw cap is also removed by [hand-of-three-discarded-every-turn-no-draw-cap](hand-of-three-discarded-every-turn-no-draw-cap.md).


Superseded by [combat-and-run-balance-strong-search-bot-sdd-closer-enemy-numbers](combat-and-run-balance-strong-search-bot-sdd-closer-enemy-numbers.md) (the draw cap and the bot harness stay in force)

## Context

SDD 7.11 asks for a challenging fight of about 4 to 5 turns that can be lost, and says its numbers are an untested starting point. With the SDD numbers (Husk 45, Imp 22, Moth 18, Harden 8, Mend 6) the starter deck cannot win: a greedy look-ahead bot never won in 30 fights, because Mend and Harden undo the little damage the starter deck can make. The SDD also warns that replayed draw cards may chain.

## Decision

- A headless balance harness lives in `tests/support/` (`CombatSim`, `run_combat_sim.gd`) and `features/combat/logic/combat_bot.gd`. The GREEDY bot enumerates sacrifice+play plans for its hand, simulates each on a clone (shuffled draw pile so it cannot peek) through the enemy turn and keeps the best; the RANDOM bot picks random legal actions. Run `godot --headless --path . -s tests/support/run_combat_sim.gd -- 100 300`.
- Card numbers stay exactly as in SDD 7.11. Enemy numbers were lowered: Husk Guardian 11 HP (Harden 4 block, Slam 4), Thorn Imp 10 HP (Scratch 6, Frenzy 10), Murmur Moth 6 HP (Mend 3, Rally +2 damage 1 turn).
- Result with the starter deck vs `abyss_trio` (seeds 1..N): GREEDY wins 96% of 100 fights, 5.9 turns on average when it wins, with about 28 of 40 health left (winning turns 3 to 12, mostly 4 to 7); RANDOM wins 0.3% of 300 fights and typically loses in about 4.5 turns.
- Draw safeguard: `CombatSettings.max_effect_draws_per_turn` (default 8, 0 = unlimited) caps cards drawn by effects per player turn. The start-of-turn refill does not count.
- Rule: designer-facing balance changes go through these data files and are checked with the sim before merging.

## Consequences

The fight is winnable by good play and nearly hopeless for careless play, but its absolute enemy health is far below the SDD placeholder because the starter deck's damage is very low and every enemy entry replays on each extension. When reward cards (Stage 3) arrive the encounter numbers will need a pass. The bot is a heuristic: it is a lower bound of what a human can do, not an optimum.
