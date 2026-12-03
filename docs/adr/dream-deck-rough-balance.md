---
type: Architecture Decision Record
title: Dream deck rough balance
description: 'Rough first balance pass for the dream deck: enemy numbers only (HP, damage, block), measured with the aim-aware STRONG/GREEDY bots on the real map; fine balance deferred to after the owner''s playtest'
tags: [combat, balance, enemies, dream-deck]
generated:
  by: arkouda/0.8.0
  at: 2026-12-03T00:59:34Z
status: stable
lifecycle: accepted
deciders: [owner]
---

# Dream deck rough balance

## Status

Accepted. Rough pass only: the fine balance is deferred to after the owner's playtest.

## Context

After the dream deck redesign and chain aim ([each-play-aims-the-whole-replay-at-one-enemy](each-play-aims-the-whole-replay-at-one-enemy.md)) the game was far too easy: the aim-aware STRONG bot won 100% of dream runs, n1 fights ended in 1.5 turns with 0 HP lost, and the boss cost 4-11 HP. The PRD [dream-deck](../prd/dream-deck.md) asks for medium difficulty (normal fights 3-5 turns, boss 6-9; HP lost by a good player out of 40: n1 4-8, n2 6-10, n4b 8-14, boss 15-24; STRONG run win 70-85%). Card designs may still change after playtesting, so this pass is deliberately rough: enemy numbers only (HP, damage, block), no card changes, `wake_bonus` unchanged (4), at most three measure/change rounds of about 20 samples each.

## Decision

Enemy numbers (old -> new; actions not listed are unchanged):

| Enemy | HP | Actions |
| --- | --- | --- |
| Grubling | 13 -> 22 | Bite 4 -> 7, Burrow block 5 -> 6 |
| Thorn Imp | 20 -> 50 | Scratch 4 -> 7, Frenzy 7 -> 14 |
| Murmur Moth | 12 -> 18 | (support unchanged) |
| Spore Mother | 24 -> 38 | Lash 6 -> 10 |
| Husk Guardian | 32 -> 48 | Slam 5 -> 8 |
| Alarm Tick | 15 -> 24 | Sting 5 -> 10 (Rattle block 4 unchanged) |
| Chitin Shell | 26 -> 32 | Snap 6 -> 10, Brace 6 -> 8 |
| Hollow Host | 30 -> 54 | Gnaw 5 -> 9 (Swell unchanged) |
| Warden Cyst | 18 -> 22 | Spit 3 -> 6 (Shield 8, Mend 6 unchanged) |
| Brood Queen | 80 -> 105 | Crush 9 -> 14, Ravage 13 -> 18, Lay Spores block 6 -> 8, Infest block 10 -> 12 |

Why: the bot blocks well, so HP alone only lengthened fights; damage was raised more than HP. Supporters stay modest: they keep lower HP than the attackers they protect (Warden 22 vs Host 54, Moth 18 vs Imp 50) and their support amounts were not raised. Chitin Shell's HP went back down (40 in round 1 made chitin_grub a 6-turn slog because of its per-card block). The boss HP was capped at 105 because Lullaby decks (no damage once the Queen molts and stops sleeping) could not finish 150.

Results (dreamrun, path n1 > n2 > campfire > n4b > boss, 20 runs per config, seeds 1..20; HP lost per won fight / turns).
Caveats found in review: this path is harder than any real one (on the map n4b follows the n2 cauldron, not the n2 fight, so a
real run has two guard fights before the boss, not three), and the n4b numbers averaged in spore_shell, which could not spawn
as a second guard of a one-exit room; it is now an n4b optional and the sim only picks guards that can spawn. The real game is
therefore somewhat easier than the table; the fine pass should simulate the real branches.

| Config | Run win before -> after | n1 | n2 | n4b | Boss |
| --- | --- | --- | --- | --- | --- |
| STRONG focus:lullaby | 100% -> 50% | 0.0/1.6 -> 4.2/3.2 | 1.1/3.6 -> 3.9/4.7 | 1.7/3.5 -> 5.2/5.1 | 10.9/6.8 -> 17.1/8.8 |
| STRONG focus:sleepwalk | 100% -> 95% | 0.0/1.6 -> 4.2/3.2 | 0.5/3.4 -> 3.1/4.6 | 1.6/3.6 -> 2.0/4.3 | 4.1/5.7 -> 3.6/5.8 |
| STRONG focus:lucid | 100% -> 75% | 0.0/1.6 -> 4.2/3.2 | 1.0/4.0 -> 5.6/6.0 | 1.7/4.4 -> 6.4/6.3 | 7.0/4.9 -> 8.7/6.0 |
| GREEDY best | 95% -> 80% | 0.6/1.7 -> 3.7/3.5 | 0.8/4.1 -> 3.0/4.9 | 0.8/3.3 -> 3.6/4.7 | 3.1/5.6 -> 5.0/6.4 |

STRONG average run win 73% (target 70-85%). Single fights after (STRONG, 20 fights): starter deck beats grub_pair and lone_imp 100% (2.8 / 3.2 turns, 6.2 / 2.1 HP lost) and the boss 5% (targets >90% / <35%). Back-row support: warden_host gives 2.7 support per turn against 18.2 damage per turn (15%, 5 turns), tick_nest 0.4 vs 15.2 (3%, 3.4 turns), both under the 40% cap and within 3-5 turns.

Remaining gaps (left for the fine pass, mostly card-side): HP lost at n2 / n4b / boss is still below target for Sleepwalk and Lucid (Charm on the boss turns its hits on its own Grubling; Lucid sequence scaling reaches 70-110 damage turns against Chitin's carapace block); Lullaby loses half its runs at the boss; GREEDY with the best picks (Sleepwalk-heavy) is not clearly worse than STRONG; lone_moth (pure support) and lone_host vs Lucid end in 1-2 turns.

Sims: `godot --headless --path . -s tests/support/run_combat_sim.gd -- dreamrun <strong|greedy> 20 0 pick=<focus:lullaby|focus:sleepwalk|focus:lucid|best>` and `-- fight strong 20 0 enc=<id> deck=<starter|school:X:n>`.

## Consequences

The run now costs health at every node and can be lost at the boss; turn counts are in or near range everywhere. Numbers are a rough first pass: fine balance (per-node HP lost, school parity, skill gap between GREEDY and STRONG, Lucid burst and Charm on the boss) is deferred to after the owner's playtest, when card designs settle. Tests do not pin any of these numbers.
