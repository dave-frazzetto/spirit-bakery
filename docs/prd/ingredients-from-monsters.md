---
type: Product Requirements Document
title: Ingredients from monsters
description: Ingredients come from the monsters the witch beats, with rarer variants, chests, enchanting, quests and a new first day; Trello cards 177 and 178 in seven steps
tags: []
generated:
  by: arkouda/0.8.0
  at: 2027-01-02T10:00:36Z
status: stable
lifecycle: approved
owner: []
resource: https://trello.com/c/D3jt0GGE
decisions:
  - every-monster-drops-its-own-ingredient-and-substance-is-no-longer-an-item
  - a-rarer-monster-is-a-small-file-over-its-base-resolved-into-one-runtime-copy
  - a-recipe-takes-one-unit-of-one-ingredient-and-only-the-dream-cake-mixes
---

# Ingredients from monsters

## Status

Approved. All decisions below are the owner's (2027-01-02). Trello cards
[177](https://trello.com/c/D3jt0GGE) (tie ingredients to combat) and [178](https://trello.com/c/k076dHwO) (update the onboarding), done together.

## Problem

Ingredients are picked from bushes and barrels, and fights pay a Substance that says nothing about the monster. No monster is worth
looking for, recipes are hard to read (three or four units plus Substance), and the first days teach systems that this changes.
Every run should show something new to chase, catch and bake with.

## Approach

Seven steps, one PR each, merged once tested and reviewed. Balance numbers are placeholders; there is no balancing round.

| Step | What | Existing ADRs it will have to change |
| --- | --- | --- |
| 1 | Monsters, ingredients, recipes; Substance out | see `decisions` above |
| 2 | Rooms and behaviours | `archetype-enemy-roster-and-a-hand-placed-encounter-ramp-by-node-level`, `miniboss-rooms-replace-plain-combat-rooms-and-pay-a-rare-pick` |
| 3 | Drop display | none known |
| 4 | Spell book tabs, enchanting, reading it in a run | `one-onboarding-per-day-for-spell-book-tabs-unlocked-by-calendar-day`, `the-spell-book-lists-recipes-by-selling-price-sorted-in-the-view` |
| 5 | Chests | `walk-in-finds-stand-round-a-gathering-spot-and-are-left-out-where-they-do-not-fit` |
| 6 | Quests, first day, phone call, rent | `orders-removed-the-cafe-is-open-from-day-one`, `go-to-sleep-is-taught-once-after-the-first-cafe-then-only-a-quiet-ring-when-the-day-is-spent-and-idle`, `a-small-pentagram-at-the-entrance-of-rooms-2-to-6-takes-the-witch-home`, `the-first-pastry-time-ends-in-a-storyboard-scene-routed-by-a-save-flag-not-a-story-beat` |
| 7 | Trees in, other gathering spots out | `ingredients-have-a-rarity-and-gathering-spots-roll-them-by-room-depth`, `edge-room-gathering-spots-are-generated-from-the-live-recipe-book`, `one-press-gives-one-ingredient-and-a-room-s-spots-share-its-total`, `gather-reactions-per-spot-kind-grant-when-the-animation-ends-flush-on-every-exit`, `tall-grass-grows-in-patches-in-the-sunken-forest-and-hides-only-the-witch`, `walk-in-finds-stand-round-a-gathering-spot-and-are-left-out-where-they-do-not-fit` |

## Requirements

**Step 1: monsters, ingredients, recipes**

- FR-1 Thirteen monsters, each with its own ingredient, edited on the monster's file (ingredient and amount). Rarer versions are small
  files that point to their base.

| Monster | Common | Uncommon | Rare | Fight |
| --- | --- | --- | --- | --- |
| Strange creature | Ghostwheat | Silver Ghostwheat | | as before |
| Walking mushroom | Chocolate Mushroom | Strawberry Mushroom | Glowing Mushroom | was Puffcap |
| Tentacle spider | Cobweb Sugar | Larva Milk | | was Brood Sac |
| Tree monster | Cherries | | Golden Cherries | new |
| Ember mite | Ember Cinnamon | | | as before |
| Giant bat | | Deep Cave Bat Wings | Moonlit Bat Wings | was Hex Moth |
| Floating eye | | Substance Eye | | was Lantern Wisp |
| Stick insect | | Sticky Caramel | | new |
| Werewolf | | Moonberries | | new |
| Black vortex | | Void Liquorice | | new |
| Fluffy armadillo | | | Cloud Marshmallow | was Shell Beetle |
| Giant toad | | | Toad Eyes | was Stone Husk |
| Floating manta ray | | | Sky Dew (x3) | new, miniboss |

- FR-2 Amounts: common 2, uncommon 2, rare 1. All monsters are placeholder boxes until they are drawn (the strange creature is drawn).
- FR-3 One recipe per ingredient, one ingredient for one pastry. Prices 2-4 / 5-8 / 10-14 by rarity. Substance Souffle becomes Cobweb Souffle.
- FR-4 Substance is no longer an item: not in recipes, drops or a counter, and no exception on a lost run. Story, timelines and
  storyboard are not changed. Cursed Wisps spoil like everything else.
- FR-5 Old saves stop loading.

**Step 2: rooms and behaviours**

- FR-6 Roaming encounters are mostly one monster. Groups at doors and on paths may have several.
- FR-7 Five behaviours in one list: Runs away, Chases, Calm, Waits, Guard. Set on the monster, changeable per place. Places at doors are
  Guard; a monster that blocks a path is Guard with notice distance 0. The guard's areas are drawn in the editor.
- FR-8 Runs away: armadillo, ember mite, strawberry and glowing mushroom. Chases: werewolf, eye, spider, strange creature. Calm: chocolate
  mushroom, stick insect. Waits: toad, bat (only its shadow shows), vortex, manta ray, tree.
- FR-9 Biomes. Forest: strange creature, mushroom, spider, tree, stick insect, armadillo (seldom). Caves: ember mite, bat, eye,
  toad, spider, mushroom. Sunlit depths: werewolf, vortex, armadillo, toad, eye, tree.
- FR-10 The chance of a rarer version is the same in every biome: uncommon 20%, rare 10%.
- FR-29 Monsters get harder by the biome they live in and by their rarity. A monster's own numbers are made for the first biome it lives in, as a
  lone fighter: two plain actions in the forest, one trick to learn in the caves, two things that work together in the depths. Met again in a deeper
  biome it gets that biome's strength percent (forest 100, caves 125, depths 150). Rarer versions are stronger on top: uncommon +25%, rare +50%
  (set on the variant files in step 1).
- FR-11 The manta ray alone replaces the five miniboss groups. The Abyss Devourer drops 4 Substance Essence and nothing else.

**Step 3: drop display**

- FR-12 The ingredient pops out where the monster fell, with its name, amount, rarity word and a rarity frame (metals and studs of the
  cards), then flies to the bag. Rarer versions are 20% bigger, with their own colour, name and studs.

**Step 4: spell book**

- FR-13 Two tabs: Recipes (all) and Baking (what can be made now), in layout A of the draft.
- FR-14 The Recipes tab can be read during a run (button beside the bag, key B), not in a fight.
- FR-15 Enchanting: a bar in the Recipes tab that keeps its progress. Five levels for 4, 8, 12, 16 and 20 of the recipe's own ingredient;
  each adds 25% to the price, at least 1 Obol. Ingredients still spoil.

**Step 5: chests**

- FR-16 From room 2 on, 20% of the rooms have one chest, in a dead end. It holds Substance Essence (50%), a rare recipe (30%) or 2 Cursed
  Wisps (20%, only once the Dream Cake is known). What a chest gave is kept after a defeat.
- FR-17 Recipes only found in chests: Black Forest Cake 12, Cloud Nine Sundae 35, Dream Cake 45 Obols.
- FR-18 One chest per biome: a bow trunk in the forest, a sleeping casket in the caves (lighter than in the draft), a walking egg in the sunlit
  depths, which potters round its spot and stands still when she is near.

**Step 6: quests, the first day, day 2**

- FR-19 Modular quests, one Resource each: when it starts, requirements (pay Obols, hand in or collect ingredients, bake, beat a monster),
  rewards (Obols, ingredients, Essence, a recipe, popularity), and whether it completes by a click or by itself.
- FR-20 A new spell book page "ToDos" appears and glows like other new pages. It lists the current quests; a click completes one when she has
  what it needs. The box in the dungeon shows only quests she can work on there.
- FR-21 First day: a quest box top left, "Collect 5 ingredients from the abyss". All of them are in two trunks in room 1 (3 Ghostwheat, 2 Cobweb
  Sugar). Opening the last one sets off the ambush. That monster drops nothing. After the fight, won or lost, Obi brings her home with all five: no
  choice of what to carry, and no going deeper.
- FR-22 Then baking and storyboard as today, and a sales screen instead of the cafe: "Opening day tips" fill her Obols up to the first star's
  live price. Obi speaks about Substance, then sleep.
- FR-23 Day 2 opens with a phone call: it rings; the witch asks what that is; Obi: the phone!; do you have phones here?; haven't
  you humans invented phones yet?; a buzzing voice; Obi hums; the call ends; "Oh well, looks like Grandma forgot to pay the rent this month
  before leaving."; the witch: "We???". Then the quest "Pay rent: 50 Obols" appears.
- FR-24 Rent: the reward is 1 Substance Essence (Grandma kept it in a drawer). No deadline, no punishment, once.
- FR-25 Day 2 has the star chart and the first cafe. The pentagram is explained on run 2.

**Step 7: gathering**

- FR-26 Gathering spots go, except trees: at most one in about half the rooms, 3 Cherries. A tree is a monster in 10 / 25 / 40% of the cases by
  biome and looks the same until she touches it. The ingredient hidden in the tall grass goes.
- FR-27 Wells stay as frequent as today and get their own places. Walk-in finds stay, round a chest or alone.

**All steps**

- FR-28 Each step updates the onboarding of the mechanics it changes (rule "Onboarding follows mechanics").

## Non-Goals

- A balancing round. Each hand-over names the numbers that shifted (fewer fights also mean fewer bones).
- Final art for the monsters, variants, ingredients and pastries.
- Changes to existing story lines because of Substance.
- New rules of combat.

## Success Metrics

- Every ingredient in the book can be found, and every one bakes a pastry of its own.
- A designer adds a monster, its drop or a rarer version in the Inspector without code.
- A won fight gives exactly its monsters' drops, also after Continue.
- A new game reaches the evening of day 1 with five ingredients, whether the first fight is won or lost.
- The playthrough and no-soft-lock tests still reach the bakery after every step.

## Open Questions

- What Substance Essence is spent on. Its sources are decided (chests, the Abyss Devourer, the rent), its use is not written down. Needed by step 5.
- Whether the silver strange creature gets its own drawing: a placeholder colour does not show on a drawn monster.
