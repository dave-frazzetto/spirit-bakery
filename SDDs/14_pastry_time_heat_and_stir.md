# 14. Pastry Time: heat and stir (SDD)

Status: draft, agreed in conversation on 2026-12-25. Replaces the timing bar of SDD 11. Jinxed pastries and their café rules (SDD 11) and the plan as recipe slots (SDD 12) stay. Checked against the repo at 4f69377 (main, 2026-12-25), where the timing bar is already built.

## Summary

The timing bar goes away. Each filled slot of the plan becomes one short bake at the cauldron where the player keeps two things steady at the same time.

- Two gauges. Heat and Stir. Both sink by themselves. Space (or a tap on the fire) pumps the heat up. Circling with the mouse (or a thumb) stirs.
- Hold both in their zone. While both gauges sit in their zone, a ring of light around the cauldron fills. When it is full, the batch is baked.
- Too high jinxes. The top of each gauge is the jinx range. Staying there for about a second jinxes the whole batch.
- Two outcomes only. Baked or Jinxed. No Good, no Perfect, no bonus pastries.
- No clock. Nothing runs out. If the player does nothing, the game waits. There is no fast forward: every bake is played.
- Every recipe has its own numbers. Zone positions and sizes, how hard one press or one circle kicks, how fast each gauge sinks. All are wide and lazy like Plain Bun (owner, after the first play); only where the zones sit and the ring differ a little.
- Green means bad in the world. Jinx smoke, the jinxed wisp on pastries and the Substance icon all turn green. Purple and white belong to the witch, so the cauldron’s brew turns purple. Gauges are the exception: green zone, red above.

## Why

- The sweeping pointer and a single press does not feel good to play.
- Holding heat and stirring a pot feels like cooking. Stopping a slider does not.
- Two hands doing two different jobs (a tap rhythm and a circling motion) is the fun part, in the spirit of the car starting minigame of GTA 6.
- A timer would be stress for no reason in a cozy game, so progress only moves while the player is doing it right.
- Good and Perfect made the result hard to read and hard to design around. Start with made it or jinxed it. Perfect can come back later.

## Flow

- The player starts the shift from the plan, as today. The “Pastry Time!” title plays, then Obi’s intro the first time.
- For each filled slot, in slot order:
  - the recipe’s icon, name and “2 of 3” appear, as today;
  - its ingredients drop into the cauldron, as today (decoration only);
  - both gauges start at zero and go live after the drop-in;
  - the player pumps and stirs until the ring is full (Baked) or the jinx takes (Jinxed);
  - the pastry pops out with its count, then the next slot starts.
- After the last slot, the results screen, then back to the bakery, as today.

A clean bake should take about 5 to 7 seconds (not much more than a Plain Bun), so a shift of three slots lands around 15 to 20 seconds.

## The two gauges

Each gauge is a level from 0 to 100 with three ranges, bottom to top:

| Range | What happens |
| --- | --- |
| Low (below the zone) | Nothing. The ring does not fill. |
| Zone | Good. With both gauges here, the ring fills. |
| Any other level outside the zone and the jinx area | Nothing jinxes. The ring drains. |
| Jinx (the recipe’s own area, above or below the zone) | The jinx builds. |

Each recipe sets where its jinx area starts and ends. Today it sits right on top of the zone in every recipe, so the player rides the edge.

### Heat

- Each press adds a fixed amount (the recipe’s heat_per_press).
- It sinks all the time at a fixed speed (heat_fall_per_sec).
- Holding the key does nothing more than one press.

### Stir

- The level follows how much the player is circling. It rises by the recipe’s stir_per_turn for a full turn around the pot, counted continuously, so half a turn gives half of it.
- It sinks all the time at a fixed speed (stir_fall_per_sec).
- So there is a stirring speed that holds the level steady. Faster climbs, slower sinks, stopping sinks.
- Either direction counts, and changing direction is fine.
- Guards against scribbling: with the mouse, movement closer to the centre than a small radius does not count. With the mouse and the touch pad, turns faster than a cap (4 per second) are not counted beyond the cap.
- The touch pad has no angle and no dead centre: the thumb’s travel counts (see Phone below).

Both levels are clamped between 0 and 100.

## Charge, jinx and grace

### The ring (charge)

- Fills only while both gauges are in their zone. A full fill takes the recipe’s charge_seconds (about 3).
- When either gauge is outside its zone, the ring drains. It does not reset. Proposed: it drains at half the speed it fills.
- Full ring: the batch is Baked.

### The jinx

- While either gauge is in its jinx range, a hidden jinx meter builds. It is full after the grace time (1 second).
- When both gauges are out of the jinx range, it clears, twice as fast as it builds.
- Full jinx meter: the batch is Jinxed, at once, whatever the ring showed.
- The ring also drains while a gauge is in the jinx range, since that gauge is outside its zone.

### No clock

- No timeout, no automatic result. An idle bake waits forever, with the gauges at zero.
- No fast forward. The button and the F key are removed.
- “Abandon the shift” stays in the game menu (nothing baked, nothing consumed), as today.
- Pause is the game menu. Everything freezes and continues on resume.

## Results per slot

| Outcome | Pastries |
| --- | --- |
| Baked | The slot’s count |
| Jinxed | The slot’s count, every one of them jinxed |

- Bakery upgrades that add pastries per slot still apply. In a jinxed slot those are jinxed too.
- Good and Perfect bonuses are removed.
- Jinxed pastries behave as in SDD 11: their own stack, 70% hated, 30% loved and paid double.

## A bake per recipe

Every recipe carries its own numbers, set by hand. The same knobs for all:

- where each zone starts and ends, and where each jinx area starts and ends (above or below the zone);
- how much one press adds to the heat, and how fast heat sinks;
- how much one turn adds to the stir, and how fast stir sinks;
- how long the ring takes to fill.

Rule for the designer (owner, after the first play): every bake is about as easy and as short as the Plain Bun's. A pricier recipe differs by its price and ingredients, not by a harder bake. Zones are wide (about 40), gauges sink slowly, one press or turn is well inside the zone, and a stir zone starts low enough to reach in 2 to 3 turns (a thumb is slower and sloppier than a mouse). Only a light flavour per recipe: where the zones sit and a slightly longer ring. The numbers of a recipe never change and are never random, so each recipe can be learned.

The numbers, all tunable by hand. “Hold” is the rhythm that keeps the gauge steady.

| Recipe | Price | Heat zone | Per press / sinks per s (hold) | Stir zone | Per turn / sinks per s (hold) | Ring | Feel |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Plain Bun | 2 | 40 to 80 | 12 / 12 (1 press per s) | 40 to 80 | 14 / 10 (0.7 turns per s) | 3 s | Wide and lazy. The teaching bake. |
| Bat-wing Biscuits | 4 | 48 to 88 | 12 / 14 (1.2) | 36 to 76 | 14 / 9 (0.6) | 3 s | A little hotter. |
| Larva Milk Custard | 5 | 30 to 68 | 12 / 10 (0.8) | 42 to 82 | 14 / 10 (0.7) | 3 s | Low heat. |
| Substance Souffle | 5 | 46 to 86 | 12 / 13 (1.1) | 30 to 68 | 14 / 9 (0.6) | 3.2 s | A gentle stir. |
| Toad-eye Tart | 8 | 44 to 84 | 12 / 13 (1.1) | 40 to 80 | 14 / 10 (0.7) | 3.2 s | The bun, a touch quicker fire. |
| Dream Cake | 14 | 46 to 84 | 12 / 12 (1) | 38 to 76 | 14 / 10 (0.7) | 3.5 s | The longest ring. |

Limits every recipe must respect (checked by a data test):

- one press is smaller than the heat zone, and one turn is smaller than the stir zone, so a single input from inside the zone can stay in it;
- the hold rhythm is humanly possible: at most 4 presses per second and 2.5 turns per second;
- each zone and each jinx area starts above 0, and the two never overlap (they may touch). The bake’s check field warns in the Inspector.

## The scene

Same Pastry Time scene, same music, same title, same recipe header and ingredient drops.

### Layout

- The cauldron is big in the centre.
- The Heat gauge (a thermometer) stands to its left, the Stir gauge to its right. Both vertical, same height, close to the cauldron so one glance reads both.
- On each gauge: the low range is dim, the zone is green (good), the jinx range on top is red (danger), the marker is white with a dark outline. In trouble the gauge shakes and flashes red.
- No bar, no third gauge. Charge and jinx are shown on the cauldron itself.

### Charging

- A ring of light around the cauldron’s rim fills as the charge grows and visibly drains back when the player slips out.
- While it is filling, the brew bubbles harder and a hum rises in pitch.
- Each press makes the fire under the pot flare (the cauldron’s existing pulse).
- The ladle in the pot follows the player’s stirring, around and around, instead of its idle back and forth.

### Jinx

- When a gauge enters its jinx range: green starts bleeding into the brew, green smoke curls up, the gauge that is in trouble shakes, and a hiss plays. This grows over the grace time.
- Pull back in time and the green clears.
- If it fills: a green poof, the whole cauldron goes green, a sour note. The pastry pops out with its green wisp and “Jinxed!”.

### Baked

- The ring closes with a flash, a warm burst from the cauldron, the pastry pops out with “x N” and “Baked!”.

## Controls

### PC

- Space: pump the heat, one notch per press (the existing pastry_press action).
- Hold the left mouse button on the cauldron and move in circles: stir. The angle is measured around the centre of the pot. Releasing the button stops the stirring.
- A click is no longer a press. No left or right handed setting is needed.

### Phone (landscape, two thumbs)

- Fire pad, bottom left: tap to pump the heat. The pad shows a little fire that flares on each tap.
- Stir pad, bottom right: circle with the thumb. Any movement of the thumb stirs: the travel counts, one turn per circumference of a circle of stir_touch_circle_ratio (0.4) times the pad’s radius, so circles, ovals and scribbles all work, with no dead centre, under the same speed cap. The ladle in the cauldron follows the thumb’s angle around the centre of the pad.
- The cauldron and both gauges stay clear in the upper middle, never under a thumb.
- The two touches are tracked separately, so tapping and circling work at the same time.

## Colour rule: green is bad

> Superseded (Trello #125, #126; ADR `red-marks-the-parasite-and-danger-green-is-the-brew-purple-and-white-are-the-witch-s`): the brew is green again, the jinx, its wisp and the Substance are red. Read "green" as "red" for the jinx in this document.

Green is the enemies’ colour and becomes the project’s colour for bad things. Purple and white are the witch’s.

- Jinx smoke in Pastry Time: green (today smoke_color is purple).
- The jinxed wisp on pastries (assets/art/ui/jinx_wisp.png, built by tools/art/build_jinx_wisp.gd): green. It is one shared overlay, so the pantry, the results, the trays and the café follow.
- Texts that say “Purple smoke” (results screen) say “Green smoke”.
- The Substance icon: the blob with one eye goes from dark purple to green, the still and every animation frame (tools/art/build_ingredient_icons.gd). Anything tinted with the old Substance purple follows.
- The gauges are the exception (owner, after the first play): a meter reads the universal way, green zone good, red danger.
- The brew (decided 2026-12-25). The shared cauldron drawing has a green brew, green glow and green bubbles today. Green bleeding into a green brew cannot be seen, and purple is the witch’s colour, so the brew, its glow and its bubbles become purple. This is changed once, in the shared drawing’s default colours, so every cauldron follows: Pastry Time and its title, the kitchen, the save icon and the boot screen. The cold brew of the kitchen becomes a dull purple.

## Results screen

- One row per slot: icon, amount, Baked or Jinxed. A jinxed row wears the green wisp.
- The banner and the celebration no longer depend on a best zone. Proposed: a shift with no jinxed slot gets the existing small celebration (the Good confetti, fireworks and jingle). A shift with a jinxed slot gets none, and the jinxed note.

## Onboarding

- Obi’s first Pastry Time lines are rewritten, with the touch variant. Proposed:
  - PC: “Easy! Tap the space bar to keep the fire going, and hold the mouse on the pot to stir in circles.” / “Keep both gauges in the green until the ring closes. Stay in the red and the pot smokes: that jinxes the batch!”
  - Touch: “Easy! Tap the fire to keep it going, and stir circles with your other thumb.” / same second line.
- The hints under the stage are rewritten for both modes.
- The onboarding catalogue’s Pastry Time summary is updated.

## Technical notes

- New resource CauldronBakeData (core/data_types/), one per recipe on RecipeData.bake, replacing RecipeData.timing_bar: heat_zone_start, heat_zone_end, heat_jinx_start, heat_jinx_end, heat_per_press, heat_fall_per_sec, stir_zone_start, stir_zone_end, stir_jinx_start, stir_jinx_end, stir_per_turn, stir_fall_per_sec, charge_seconds. Editable in the inspector. A recipe without one uses PastryTimeSettings.default_bake.
- New node-free logic in features/pastry_time/logic/:
  - CauldronBake: the state (heat, stir, charge, jinx) and step(delta, presses, turns) -> RUNNING / BAKED / JINXED. No frame time or randomness inside, so it is testable and a bot can play it.
  - StirTracker: turns a stream of pointer positions around a centre into turns (for the mouse: angle unwrapping and the minimum radius; for the touch pad: finger travel; for both: the speed cap).
- PastryTimeSettings: remove max_sweeps, default_bar, good_bonus, perfect_bonus; add default_bake, charge_drain_factor (0.5), jinx_grace_sec (1.0), jinx_clear_factor (2.0), stir_min_radius, stir_max_turns_per_sec (4), stir_touch_circle_ratio (0.4).
- ShiftResult.zones becomes one result per slot (Baked or Jinxed); best_zone() becomes “no slot jinxed”. YieldLine drops bonus and keeps a jinxed flag. YieldCalculator drops the bonus.
- PastryTimeScene: the bar states become ready, baking, result. TimingBarView is replaced by a gauge view (used twice), a charge ring on the cauldron and the two touch pads. The fast forward button and its key are removed. The mouse click and the full screen tap no longer press.
- Cauldron (shared drawing): a way to drive the ladle from an angle, and a green jinx mix for the brew and smoke. Its default brew_color, cold_brew_color, glow_color and bubble_color change from green to purple. pulse() is reused for the fire flare.
- Removed: TimingBar, TimingBarData, TimingBarView, tests/unit/test_timing_bar.gd, the bar numbers in the recipe files.
- Test hooks: the instant mode takes one result per slot (KEY_INSTANT_ZONES and auto_finish_zone renamed to match). tools/pastry/pastry_time_probe.gd is rewritten to hold the gauges at chosen levels for screenshots.
- A quit in the middle of a shift still means it never happened.

## Economy

Removing Good and Perfect removes pastries from every shift, so the income targets of SDD 12 will move.

- The economy simulation (tests/support/economy_sim.gd) replaces its press model with a bot that plays the real CauldronBake logic, with a reaction delay and input noise per player profile, so jinx rates come from the recipes’ own numbers.
- Re-run it and re-tune prices or amounts so the targets still hold, above all about 20 obols for an okay first day. Update docs/balance/.

## Tests

- Unit, CauldronBake: heat rises per press and sinks over time; stir rises per turn and sinks; clamping; the ring fills only with both in zone and takes charge_seconds; it drains and never resets; the jinx builds in the jinx range of either gauge, clears after pulling back, and ends the bake at the grace time; a full ring bakes; idle forever stays running.
- Unit, StirTracker: a full circle is one turn in both directions; half a circle is half; movement inside the minimum radius counts nothing; the speed cap.
- Unit, data: every recipe has a valid bake within the three limits above.
- Unit, yields: Baked gives the count, Jinxed gives the count all jinxed, upgrade extras included, no bonus anywhere.
- Integration: a shift of three slots ends on the results screen with three results; no fast forward exists; pause and resume; abandon; no soft lock; the full day loop still completes.
- Simulation test: the income targets hold after the re-tune.
- Presentation: screenshots and a recorded shift on desktop and with --touch in landscape, including two thumbs at once.
- Run tests/run_tests.sh, then tests/run_tests.sh full before merging.

## Docs

- New PRD “Pastry Time heat and stir” and an ADR “Pastry Time is a two gauge hold per plan slot, baked or jinxed, with no clock”, superseding pastry-time-is-one-timing-bar-per-plan-slot-with-a-hand-made-bar-per-recipe and the bar parts of docs/prd/pastry-time-timing-bar.md.
- An ADR for the colour rule: green marks bad things, purple and white are the witch’s.
- Update docs/prd/night-shift.md, docs/prd/cafe-and-popularity.md (smoke colour), the balance docs, the feature READMEs and the root CLAUDE.md.

## Acceptance

- Pastry Time shows two gauges and the cauldron for each filled slot, and no timing bar.
- Space, or a tap on the fire pad, raises the heat by one notch. Circling with the mouse held, or with a thumb on the stir pad, raises the stir. Both sink by themselves.
- The ring fills only while both gauges are in their zone, drains when they are not, and a full ring bakes the slot.
- About one second in the jinx range jinxes the batch. Pulling back in time clears it.
- The outcomes are Baked and Jinxed only. No bonus pastries.
- Doing nothing leaves the bake waiting. There is no fast forward.
- Every recipe is about as easy and as short as Plain Bun.
- On a phone in landscape, both thumbs work at once and neither covers the cauldron or the gauges.
- Jinx smoke, the jinxed wisp and the Substance icon are green. Nothing good is shown in green, except a gauge’s safe zone (green, with red above it).
- The cauldron’s brew, glow and bubbles are purple wherever a cauldron is drawn, and the green of a jinx reads clearly against it.
- The simulation report still shows about 20 obols for an okay first day.
- Fast and full test suites pass.

## Suggested slices

- CauldronBake, StirTracker, CauldronBakeData for all six recipes, results and yields without bonus, unit tests. A bare scene with two gauges, playable on PC.
- The cauldron feedback: charge ring, fire flare, ladle following the stir, green jinx build and poof, sounds.
- Phone controls: the two pads and multi-touch.
- The colour pass: wisp, smoke, texts, Substance icon, brew.
- Onboarding lines, results screen, removal of the bar and fast forward, economy re-tune, docs.

## Risks and open points

- Guesses, not decisions yet: the ring drains instead of resetting, at half speed; one second of grace, clearing twice as fast; the gauges start from zero for every slot; the small celebration on a clean shift. All are single numbers or one rule in the settings.
- Purple brew next to purple things. The hexes stage flares the cauldron purple and gold, and the witch’s own effects are purple. Check the purple brew still reads there and against the dark pot, and pick the shade with that in mind.
- Nothing pulls toward danger. Without a bonus, the only tension is in the tuning. If playing safe at the bottom of the zone is always enough, the jinx range never matters. The owner chose easy over tense for every recipe; if it feels flat, Perfect comes back as the next step.
- Stirring by speed versus counting circles. The spec counts turns continuously. If it feels mushy, counting whole circles is a small change inside StirTracker.
- Circling fatigue. Fast circles on a trackpad or a small phone are tiring. Keep the hold rhythm of every recipe at or under about 2 turns per second and test on a trackpad.
- Mashing. Space mashing overshoots into the jinx range by design. Check that Plain Bun forgives it.
- Shift length. Three or four bakes with no skip must stay short. If a shift regularly passes 40 seconds, shorten the ring times first.
- Income. The economy has to be re-tuned in the same change, or the first days come up short.

## Out of scope

- Perfect, bonus pastries, or any grading beyond Baked and Jinxed.
- Controller mapping, and a left handed swap of the phone pads.
- Final art and sounds. Everything new is placeholder.
- Changes to the plan screen, the café rules for jinxed pastries, recipes or ingredients.
