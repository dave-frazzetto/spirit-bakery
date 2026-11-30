---
type: Architecture Decision Record
title: 'Combat and run balance: strong search bot, SDD-closer enemy numbers'
description: A search bot plays whole turns on engine clones; enemy numbers retuned (Husk 12 HP, Harden 5, Slam 5, Frenzy 15) so the strong bot wins about 97% of single fights in 5 turns and about 60% of 3-fight runs; supersedes the first balance ADR.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T16:08:54Z
status: stable
lifecycle: accepted
deciders: []
---

# Combat and run balance: strong search bot, SDD-closer enemy numbers

## Status

Accepted. Supersedes [combat-balance-bots-tuned-enemy-numbers-and-draw-cap](combat-balance-bots-tuned-enemy-numbers-and-draw-cap.md).

## Context

SDD 7.11 asks for a challenging fight of about 4 to 5 turns if played well, that can be lost; SDD 11.6 asks for "ok balanced" combat. The first balance pass tuned the enemies down to Husk 11 HP, Imp 10, Moth 6, Harden 4, Mend 3 because its one-step greedy bot won 0/30 at the SDD numbers. That bot is weak: at those numbers the fight was trivial for a thinking player (the greedy bot already won 96%, the better bot 100% with about 33 of 40 HP left), and a dungeon run (three combats, health carried over, campfire, reward cards) was never measured.

Key dynamics: enemy entries replay every time the player extends the sequence, so a good player often breaks the sequence early in a turn to clear enemy cards and then builds a fresh ascending chain; Harden, Frenzy and Slam replays punish extending carelessly.

## Decision

**A strong bot.** `CombatBot.Policy.STRONG` uses `CombatPlanner` (`features/combat/logic/combat_planner.gd`). Per decision it searches action sequences (play / sacrifice) on `CombatEngine.clone()`s, de-duplicating equivalent states (hand multiset, mana, health, block, Sugar, enemy health and block, sequence signature), capped at 700 nodes (the search is normally exhausted below the cap; a turn takes about 0.2 s). Each node is scored after ending the turn on a clone, so the enemies really act: witch health (extra weight under 25 health), enemy health plus block, bonus per dead enemy, the damage of the enemies' next intents (`intent_damage`), a penalty when those intents could kill, and the enemy entries still in the sequence (they replay on the next extension). It plays fair: the clone's draw pile is re-shuffled with the bot's own RNG (it never sees the real draw order or future draws), it replans after any step that drew cards, and it does not touch the real engine. Greedy and random bots are kept. Search weights are sim-only knobs (`CombatPlanner.overrides` for experiments); the sweep showed the result barely moves with them, the decision is dominated by enemy numbers.

**Sims** (`tests/support/`, headless): `run_combat_sim.gd -- <fight|run|cards> <strong|greedy|random> <n> [offset]` (use several processes with different offsets, the strong bot needs about 1 s per fight). `CombatSim` = one fight, starter deck vs `abyss_trio` at 40 HP, with median / p25 / p75 won turns. `CombatRunSim` = a whole run: three fights with health carried, after each win the best of a 3-card offer from `data/dungeon/reward_pool.tres` via the real `RewardGenerator` (best by measured rank, see `REWARD_RANK`: starter deck plus that card at 24 HP), and a campfire (+one third of max health) before the third fight on every second run, which is where every route of `abyss_map.tres` has one. Cauldron, altar and shop are not simulated.

**Numbers** (data only, no code): Husk Guardian 12 HP (was 11; SDD 45), Harden 5 block (was 4; SDD 8), Slam 5 (was 4; SDD 4), Thorn Imp 10 HP (SDD 22), Scratch 6 (SDD 6), Frenzy 15 (was 10; SDD 10), Murmur Moth 6 HP (SDD 18), Mend 3 (SDD 6), Rally +2 for 1 turn (SDD). Roles hold: Husk tank (highest HP and block), Imp hard hitter (Frenzy), Moth frailest support. Card numbers and `combat_settings.tres` are unchanged.

Why the HP cannot get nearer the SDD: the starter deck deals only a few points per turn, and at 25/14/9 HP the strong bot needs a median of 11 turns (85% win); at 18/12/8, 7 turns. To keep the median at 4 to 5 turns the total enemy health has to stay near 28; the difficulty is then carried by enemy damage (Slam 5, Frenzy 15) so a careless or unlucky player loses.

**Rally decision.** (Replaced by `turn-scoped-sequence-auto-end-turn-enemy-actions-outside`: with enemy actions out of the sequence a 1-turn Rally would do nothing, so it now lasts 2.) Rally stays 1 turn: it expires at the start of each enemy's next turn, before that enemy acts, so it boosts only the replays of enemy entries during the player turn, never the enemies' own next attacks. We measured the alternative (duration 2, which also boosts the enemies' own next actions): it cost the strong bot only about 1.5 health per fight in single fights but cut the run win rate from about 73% to 57% at the same other numbers, and the SDD says "1 turn". The Moth's Rally therefore punishes extending the sequence (a kill-the-Moth-first incentive), not the incoming hits. If a designer wants a stronger Moth, set `data/statuses/damage_up_rally.tres` `duration` to 2 and re-run the sims.

**Results** (final numbers, `fight`: starter deck vs abyss_trio at 40 HP, seeds 1..N; `run`: three fights, campfire on half the runs):

| Bot | Single fight win | Won turns median (p25 / p75) | HP left when won | Run win |
| --- | --- | --- | --- | --- |
| STRONG | 98.0% (196 / 200) | 5 (5 / 6) | 23.0 / 40 | 62.0% (200 runs; fights reached 200 / 198 / 159) |
| GREEDY | 72.5% (200 fights) | 6 (5 / 7) | 16.9 / 40 | 15.0% (100 runs) |
| RANDOM | 0% (0 / 400) | none | none | 0% (100 runs, all lost in fight 1) |

STRONG turns histogram (won fights): 3: 11, 4: 31, 5: 77, 6: 40, 7: 25, 8: 9, 9: 2, 10: 1. The 98.0% sits a hair above the 97% target; sampling error of 200 fights is about 1 point (an earlier 100-fight sample of the same data gave 97%). Making it harder lowered the run win rate by about 5 points per point of single-fight win, so the numbers were kept.

Tuning trail (strong bot, fights / runs): SDD numbers 0 / 40 wins; 25/14/9 HP median 11; 11/10/6 with Slam 6-7: too easy; Slam 5 Scratch 6 Frenzy 14 gave 98% / 57% (Rally 2 turns) and 99% / 73% (Rally 1 turn); Frenzy 16 98% / 51%; Scratch 7 98% / 54%; Harden 6 Mend 4 raised the median to 6.

Reward ranking measured at the final numbers (starter deck plus one card, 24 HP, 60 fights, strong bot): Dream Sugar Storm 100% (median 2 turns), Obi's Lullaby 95%, Abyssal Eclair 95%, Cinnamon Kick 93%, Sticky Sweep 92%, Spirit Whisk 88%, Grandmother's Recipe 88%, Iced Bulwark 87%, Feast of Sweets 83%, Heart Tart 75%, Caramel Snare 70%. Dream Sugar Storm is far stronger than the other rares (it ends fights in about two turns); card numbers were not changed here, but it is the first candidate if rewards make runs too easy.

## Consequences

The fight is losable by a careful but unlucky player and by greedy-level play, hopeless for random play, and a run is decided mostly in the second fight (the witch enters it with about 23 health and no campfire). Enemy health stays far below the SDD placeholders by necessity; if cards are buffed or a bigger starter deck is introduced, re-run the sims (`tests/unit/test_combat_balance.gd` only guards loose bounds with a handful of seeds). The strong bot is a one-turn lookahead with a heuristic evaluation, still a lower bound of a human. Full-loop tests that play real fights with the greedy bot at fixed seeds depend on these numbers.
