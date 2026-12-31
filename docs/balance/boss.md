# The Abyss Devourer's two-phase fight

The boss's numbers after SDD 15, tuned for a day 6 witch. Only the boss changed: no card, star or other enemy. The owner
chose this set on 2026-12-31 from two finalists and closed the tuning there.

| | Placeholder | Now |
| --- | --- | --- |
| Body health (`data/enemies/abyss_devourer.tres`) | 300 | 130 |
| Eye health (`data/enemies/abyss_devourer_eye.tres`) | 80 | 26 |
| Strike | 9 | 10 |
| Gaze | 6 | 5 |
| Flicker | 2 x 3 | 2 x 2 |

Unchanged: the phase 1 loop (attack 9, 2 parasites, 6 block), Wither 2 Frail, Harden 6 block, Shelter 1 charge, and the
eye's +1 damage after each of its turns.

## Setup

- **Decks:** `data/decks/day6_{tempt,block,attack}.tres`, 15 cards each: a likely deck of a run, not the best possible one.
  They only hold cards of the starter deck and the reward pool (`test_reference_decks_are_decks_a_run_can_build`).
- **Stars:** Obi's of day 6 (`data/balance/day_progress.tres`), which give her 60 maximum health.
- **Starting health:** 30 of 60. In sampled day 6 route runs she reached the boss 21 times, with 29.5 on average (14 to 50).
- **Bot:** STRONG, free to aim at the body or the eye.

```sh
$GODOT --headless --path . -s tests/support/run_combat_sim.gd -- fight strong 100 1000 enc=abyss_devourer deck=day6_block hp=30 day=6
```

## Results

100 fights per deck. They were run with the numbers overridden in memory, before they were written to the data files.

| | Target | Tempt | Block | Attack | All |
| --- | --- | --- | --- | --- | --- |
| Win rate | about 65%, decks within 5 points | 67% | 78% | 63% | 69% |
| Fight length, turns | 13-14 | 15.8 | 17.3 | 10.0 | 14.4 |
| Body at half health, turn | about 5 | 6.4 | 7.0 | 4.3 | 5.9 |
| Phase 2, turns | 7-8 | 9.4 | 10.2 | 5.7 | 8.4 |
| Health left after a win | at most 30% | 16% | 18% | 13% | 16% |
| Eye killed first | | 81% | 94% | 96% | 90% |

With 100 fights a win rate is good to about 10 points either way.

The other finalist (body 130, eye 20, Strike 12, the rest the same), 200 fights per deck: 79% / 69% / 56.5%, 13.7 turns. Its
length is closer to the target, its decks lie further apart. With the placeholder numbers the bot lost all 6 fights tried.

## Known gaps

- The block deck wins more often than the target band.
- Length depends on the deck: attack ends about 6 turns before the others. The average is near the target, no single deck is.
- **Not measured:** whether killing the eye first wins at least as often as rushing the body (SDD 15's extra check). The owner
  closed the tuning before it ran. To run it, add `focus=eye` or `focus=body` to the command above.
- The route sim's boss win rates per day (README) are older than this fight and were not measured again.
