# Performance: measurements and method

Rules and budget: `.claude/rules/performance.md`. This file holds the numbers behind them and how to get new ones.

## How to measure

```sh
tools/web_shots/build.sh . <out>                                        # once per change of the game, no window
node tools/perf/web_bench.mjs <out> --repeat 4                          # all scenes, 1920x1080
node tools/perf/web_bench.mjs <out> --size 2880x1620                    # a sharp (Retina) laptop screen
node tools/perf/web_bench.mjs <out> --size 1688x780 --touch [--throttle 4]   # phone size, and with a slow processor
node tools/perf/web_bench.mjs <out> --scenes boss --switches edge_fog   # what one thing costs (tools/perf/switches.json)
node tools/perf/web_bench.mjs <out> --hitches all                       # single long frames: rooms, first fight, book
```

- Stop other heavy work and plug the Mac in. Compare before and after in one session, alternating (before, after, before, after).
- `gpu` is the graphics chip, `gpuP` the cost of the draw calls, `main` the game's own code. `wait` is not chip time.
- Savings do not add up: they overlap.
- Never judge something that removes a wait with `--throttle`: Chrome stretches it (the "scissor" question looked like 8-10 ms and is nothing).

## Before and after, 2027-01-01

Milliseconds per frame, medians, old and new build alternated twice on the Intel MacBook Pro 13 (2017, Iris Plus 650), headless Chrome.
60 frames a second needs 16.7 or less. "Slow processor" is phone size with the page's main thread slowed 4x: a stand-in, not a phone;
those numbers vary by several ms. Bloom was still on in all of them.

| Scene | 1920x1080 | 2880x1620 | Phone size | Slow processor |
| --- | --- | --- | --- | --- |
| Forest | 11.9 > 9.8 | 26.6 > 22.4 | 9.0 > 7.1 | 20.5 > 11.7 |
| Caves | 12.0 > 10.1 | 27.3 > 23.6 | 8.6 > 6.4 | 20.6 > 10.9 |
| Sunlit depths | 9.9 > 7.0 | 20.5 > 14.7 | 8.2 > 6.6 | 20.1 > 12.0 |
| Boss room | 10.3 > 7.2 | 14.5 > 13.2 | 8.7 > 6.8 | 23.2 > 15.3 |
| Fight, four enemies | 12.8 > 11.2 | 25.4 > 22.8 | 12.0 > 8.3 | 26.0 > 20.4 |
| Level-up offer | 14.3 > 11.4 | 28.6 > 25.9 | 9.4 > 7.0 | 19.9 > 12.7 |
| Bakery | 11.5 > 6.4 | 15.0 > 13.7 | 8.1 > 6.6 | 15.5 > 9.7 |
| Spell book | 18.1 > 9.3 | 22.3 > 19.2 | 13.7 > 8.9 | 28.2 > 18.3 |
| Cafe | 10.2 > 8.5 | 12.5 > 11.0 | 10.9 > 9.2 | 22.8 > 17.9 |
| Espresso game | 11.0 > 6.4 | 13.3 > 8.9 | 11.3 > 5.7 | 23.2 > 12.1 |
| Pastry Time | 11.6 > 4.0 | 13.6 > 6.4 | 11.9 > 4.6 | 17.1 > 10.1 |
| Grimoire | 5.4 > 3.6 | 7.7 > 7.2 | 5.0 > 3.5 | 8.8 > 5.7 |
| Main menu | 4.8 > 3.2 | 7.5 > 6.0 | 4.3 > 2.7 | 6.4 > 4.6 |

**The pixel-art main menu and map (2027-01-02)**, old and new build one after the other, 1920x1080, one round: main menu 3.9 > 3.3 ms (33 > 26 WebGL
draw calls), map over the first forest room 8.8 > 9.2 ms (122 > 125), within the spread of the measurement.

**Bloom** was then turned off. Switched off in the new build it saved, at 2880x1620, 6.3 ms in the forest, 5.9 in the caves and 6.2 in the
fight (1.7, 1.7 and 1.1 at 1920x1080). That leaves about 16 to 17 ms there. Phones never had it.

**The level-up screen** then got an opaque background with the 3D off behind it (owner's choice): worth 18.7 ms at 2880x1620 and 5.5 at 1920x1080
when switched off in the old build.

**The pixel-art bakery screens** (2027-01-02, another session, a busy machine: compare only within a row). WebGL draw calls and
processor time of the page's main thread, 1920x1080: spell book 393 > 297 calls, 4.6 > 4.1 ms; full cafe 289 > 276, 4.0 > 3.1 ms.
Phone size: spell book 393 > 297, 3.9 > 3.5 ms; cafe 296 > 281, 3.9 > 3.1; Pastry Time 65 > 38, 2.5 > 2.7; espresso 122 > 99, 3.1 > 2.4.
**2027-01-02, the pixel fight screen** (balls of health and mana, piles as cards), fight with four enemies, before > after in one
session: WebGL draw calls 259 > 228 at 1920x1080 and 264 > 233 at phone size; the time of a frame is the same within the noise
(median 10.8 > 10.7 ms and 10.7 > 10.1 ms).
**The pixel-art crystal ball** (2027-01-02, Trello #200) replaced seven soft layers by two. Same laptop, builds alternated twice with other
work running, medians, old > new: half way into the ball 5.1 > 4.5 ms at 1920x1080, 9.2 > 7.8 at 2880x1620, 4.2 > 3.9 at phone size; picking a card
4.9 > 4.2, 10.3 > 8.6 (one round) and 4.3 > 3.8. Draw calls 35 > 28 and 54 > 49.

## What each thing cost before the changes

Milliseconds of the graphics chip unless said otherwise. "-": within the noise.

| Thing | 1920x1080 | 2880x1620 | Note |
| --- | --- | --- | --- |
| Edge fog | 2.3 forest, 2.9 sunlit, 3.8 boss | 4.5, 6.3, 9.0 | now about 2 less at 2880x1620 |
| Cave rock behind the platform | 2.7 forest, 2.8 sunlit, 0.5 boss | 5.8, 6.5 | unlit in the pale rooms now; the forest's stays |
| Bloom (forest, caves, fights) | 2.2 | 5.5 | off now |
| Floor shader | 0.6-0.7, boss 1.2 | 1.6, 1.0, 2.7 | kept: no faster version gave the same pixels |
| Dungeon lamps and sun | 0.8 forest, 0.5 sunlit | | bakery lamps and sun 2.5 |
| Vignette | 0.3-0.4 | 0.4 | |
| Bakery cauldron | 4.2-4.7 of the frame | | one batch of shapes now |
| Pastry Time cauldron | 7 of the frame, mostly bubbles | | one batch of shapes now |
| Save icon's hidden cauldron | 1-3 of the game's code, every screen; 5-6 with a slow processor | | asleep while hidden now |
| Billboards, shadows, glows, stars facing the camera | 0.3-0.9 of the game's code; about 2 with a slow processor | | only when something moved now |
| All enemies | up to 0.5 of the game's code | | |
| Birds, parasite eyes, stars, grass sway, enemy frames | - | | no reason to cut them |

## Still over the budget, or open

- At 2880x1620: the spell book (the bakery behind it).
- With the slow processor: the four-enemy fight, the spell book and the cafe (the cafe is also over the phone's 8 ms).
- Single long frames: walking into the next room stops for about 0.5 s (1.6 s with the slow processor) while it is built. Parts:
  `RoomBuilder.build`, the walls and edge fog, the cave rock, the floor tiles, the grass. Covered by the map, not improved yet.
- Not measured: a real phone, Safari, Firefox, a Windows laptop, the desktop builds.
- Tried and dropped: 3D at a lower resolution (about 6 ms at 2880x1620 in the forest, but it blurs the pixels and makes the cafe slower), two
  fog layers (1-2 ms), the cauldron at 30 pictures a second (nothing left to gain), branches in the floor shader.
