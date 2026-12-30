---
type: Product Requirements Document
title: Dream deck
description: 'Combat redesign: three dream schools (Lullaby sleep, Sleepwalk charm, Lucid sequence-bending), new keywords, a new card set, parasite enemies that each punish one autopilot habit, and the Brood Queen boss, aiming for medium difficulty.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-02T19:25:04Z
status: stable
lifecycle: approved
owner: []
decisions: [cards-target-the-front-enemy-or-every-enemy-with-sweep, each-play-aims-the-whole-replay-at-one-enemy, played-cards-stay-in-the-sequence-until-it-breaks-or-clears, dream-statuses-and-keywords-in-the-combat-engine, sugar-retired, reward-offers-lean-toward-the-decks-dream-schools, sequence-combinations-link-each-card-to-the-previous-one, static-mana-pool-flat-sacrifice-and-play-preview-on-a-clone, turn-scoped-sequence-auto-end-turn-enemy-actions-outside]
---

# Dream deck

## Status

Approved

## Problem

Combat had become a pile of numbers. Cards were "deal X" / "block Y" with little to tell them apart, the only live
link was cost +1, so every turn played the hand in the one forced ascending order, and the enemies tested nothing:
they hit, the player hit back harder. This is the critique of Vampire Crawlers (too easy): ascending combos remove
choices and standard enemies are no threat. The sequence replay, the game's novelty, did not matter much because
the order was forced anyway.

## Approach

Give the deck a theme (Obi is the familiar of dreams) and three dream schools that each use the replay in a
different way, add a few keywords the engine understands, and replace the generic enemies with parasite-infested
spirits that each punish one autopilot habit. Links stay cost +1, with a Wildcard card as the ladder reset. The
target is medium difficulty, between Vampire Crawlers (too easy) and Monster Train (hard).

## Requirements

### Core rules (kept and added)

1. Mana 3 per turn, any card sacrificed for 1 mana, hand 5 (PRD `static-mana-pool`).
2. Links: only cost +1. Same cost and same colour are switched off in `data/combat/combat_settings.tres`,
   descending stays off. New **Wildcard** (`CardData.wildcard`): links to anything and anything links to it, so it
   restarts the cost ladder. A card that does not link breaks the sequence.
3. Every play replays the whole sequence: in a chain of N cards the first resolves N times, the second N-1 ... the
   new card once. Position in the chain decides how often a card fires.
4. A played card stays in the sequence until the sequence breaks or clears at the end of the turn; only then does
   it go to the discard pile. Sacrificed cards go straight to the discard pile.
5. Chain aim (owner decision, "everything follows"): every play may aim at a living enemy, and the WHOLE replay
   of that play (every earlier card resolving again, plus the new card) hits the aimed enemy, statuses included
   (a Lull at the front of the chain puts each newly aimed enemy to sleep; any hit still wakes a sleeper). Not
   aiming keeps the current aim, which persists across plays and turns; the first aim is the front enemy, and when
   the aimed enemy dies (also mid-replay) the aim falls back to the front enemy. Cards with **Sweep**
   (`CardData.sweep`) still hit every enemy; self effects (block, heal, draw, mana, self-damage) just fire on the
   witch. Only a card that itself hits a single enemy (`CardData.hits_aimed_enemy`) can aim (owner decision after
   the first playtest): dragging it out of the hand shows the aim arrow, and dropping it on an enemy (also the
   dungeon overlay badges) aims the play. Cards that target no enemy (block, draw, self buffs) and Sweep cards show
   no arrow and play wherever they are released outside the hand, keeping the aim; a double click or a drop on the
   sequence keeps the aim too, and a marker shows the current aim. Card data stays "front, self or Sweep"
   (`OPPONENT_FRONT` means "the aimed enemy"). The engine keeps its other target rules for enemy actions
   (ADR `each-play-aims-the-whole-replay-at-one-enemy`).

### Keywords

- **Once**: the effect happens only on the card's first resolution, never on replays (draw, mana). Rules text
  "Once: ...".
- **Afterimage**: the effect happens only on replays. Rules text "Afterimage: ...".
- **Sleep** (status `sleep`, duration 1): a sleeping enemy skips its turn; each skipped turn counts it down.
  Re-applying refreshes it, it never stacks.
- **Rude Awakening** (a card ability, `DamageEffect.awakening_bonus`, rules text "Rude Awakening +N"): when this
  hit wakes a sleeping enemy it deals +N damage. Any hit wakes a sleeper, but a hit without the ability just wakes
  it, with no bonus (owner decision after the first playtest; the old global `wake_bonus` is gone). An enemy with a wake status gets it on waking (Restless: immune to Sleep for 1 turn).
- **Charm** (status `charm`, duration 1): on its turn a charmed enemy attacks the other enemies, or itself when it
  is alone; its support (block, heal, buffs) stays on itself and its spores scatter. It never shields the witch, and the witch's cards still
  target it as an enemy.
- **Spores** (owner decision after the first playtest): an enemy attaches a spore to a random card of the witch's
  deck that has none (draw pile first, the hand when the draw pile has none left). The card shows a parasite
  overlay. Playing it also triggers the spore once (2 damage to the witch; replays do not trigger it again); it
  can still be sacrificed for mana, which does not trigger it. Whenever the card goes to the discard pile (broken
  or cleared out of the sequence, or sacrificed) the spore falls off. Spores exist for the fight only.
- Hovering any card (hand, piles, rewards, shop, cauldron, deck picker) shows a box beside it explaining the
  keywords in its text (glossary `data/ui/keyword_glossary.tres`).
- **Echo**: earlier cards of the sequence resolve again now (1 = the card before, 0 = every card before).
- Bonuses can count cards in the sequence, sleeping enemies or charmed enemies.
- Enemy statuses tick after the enemy acts (duration N covers its next N turns).

### The three schools (`CardData.School`)

- **Lullaby**: put enemies to Sleep, then hit them for Awakening. With replay, Lull (0) > Pillow Jab (1) > a 2-cost
  card sleeps, wakes with a bonus hit, sleeps again, wakes again. Ending the chain on a Sleep card keeps the enemy
  locked (it skips its turn); ending on a hit deals more but wakes it.
- **Sleepwalk**: Charm enemies so they hit each other (or themselves when alone); strong against groups.
- **Lucid**: bends the sequence: Wildcards, Echo, Once / Afterimage, scaling with sequence length.

### Cards (first numbers; the balance pass tunes them)

Format: name, cost, kind, effects. W = Wildcard.

Starter (no school): 4 Pinch, 3 Flour Shield, 2 Rummage, 1 **Yawn** (2, utility: Sleep). Yawn replaces Warm Bun.

| School | Rarity | Card |
| --- | --- | --- |
| Lullaby | common | Lull (0, utility): Sleep |
| Lullaby | common | Pillow Jab (1, attack): 4 damage, Awakening +3 |
| Lullaby | common | Hush Ward (1, defense): 4 block, +3 per sleeping enemy |
| Lullaby | uncommon | Counting Sheep (0, utility): Once: draw 1; Afterimage: Sleep 1 |
| Lullaby | uncommon | Rude Awakening (2, attack): 6 damage, Awakening +6 |
| Lullaby | uncommon | Dreamless (1, utility): Once: Sleep for 2 |
| Lullaby | rare | Nightcap (3, attack): Sweep, 5 damage, Awakening +4 |
| Lullaby | rare | Deep Slumber (3, utility): Sleep 2 |
| Sleepwalk | common | Beckon (2, utility): Charm |
| Sleepwalk | common | Puppet Strings (0, attack): 2 damage, +3 per charmed enemy |
| Sleepwalk | common | Sleepwalker's Guard (1, defense): 5 block, +3 per charmed enemy |
| Sleepwalk | common | Sweet Nothings (0, defense): 2 block; Once: draw 1 |
| Sleepwalk | uncommon | Lead Astray (2, utility): Once: Charm 2 |
| Sleepwalk | uncommon | Turned Against (1, attack): deal the target's intended attack damage to it |
| Sleepwalk | uncommon | Marionette Dance (2, attack): Sweep, 2 damage +4 per charmed enemy |
| Sleepwalk | rare | Mass Somnambulism (3, utility): Charm 2 |
| Lucid | common | Drowsy (0, defense, W): 3 block |
| Lucid | common | Lucid Strike (1, attack): 2 damage, +2 per card in the sequence |
| Lucid | common | Daydream (1, attack, W): 3 damage; Once: gain 1 mana |
| Lucid | common | Lucid Ward (2, defense): 3 block, +2 per card in the sequence |
| Lucid | uncommon | Echo (1, utility): the card before this one resolves again |
| Lucid | uncommon | Déjà Vu (`deja_vu`, 2, attack, W): Afterimage: 7 damage |
| Lucid | uncommon | Waking Thought (0, utility): Once: draw 2 |
| Lucid | rare | Dream Within a Dream (3, utility, W): Once: every card before this one resolves again |

The spore, not a card in any pile: **Spore** (`data/cards/spore.tres`): its effect (2 damage to the witch)
resolves when a spored card is played (see the Spores keyword).

The old reward cards (abyssal_eclair, caramel_snare, cinnamon_kick, dream_sugar_storm, feast_of_sweets,
grandmothers_recipe, heart_tart, iced_bulwark, obis_lullaby, puffy_guard, spirit_swipe, spirit_whisk,
sprinkle_sugar, sticky_sweep, sugar_rush, warm_bun) and the `sugar_engine` deck are deleted; Pinch, Flour Shield
and Rummage stay.

### Enemies: spirits taken over by parasites (placeholders)

Each enemy shows its traits under its name and punishes one autopilot habit.

| Enemy | HP | Loop | Punishes |
| --- | --- | --- | --- |
| Grubling | 13 | Bite 4, Bite 4, Burrow (block 5 self) | nothing: swarm filler |
| Alarm Tick | 15 | Rattle (wake all allies, block 4 to all allies), Sting 5; immune to Sleep | Sleep-only play; usually at the back |
| Hollow Host | 30 | Gnaw 5 and Swell every turn (+2 damage, permanent, stacking) | slow play |
| Spore Mother | 24 | Infest (spores on 2 cards), Lash 6, Lash 6 | careless chains (a Spore at the front replays its self-damage) |
| Chitin Shell | 26 | Snap 6, Snap 6, Brace (block 6); +2 block every time a player card resolves | long chains of small hits |
| Warden Cyst | 18 | Shield (block 8 to the ally in front), Mend (heal 6 the most damaged ally), Spit 3 | always hitting the front |

Thorn Imp, Murmur Moth and Husk Guardian stay as they are.

> Since SDD 15 the boss is the Abyss Devourer everywhere: `brood_queen` in this PRD is `abyss_devourer`, `queen_*` is `devourer_*`.

**Boss: Brood Queen** (80 HP, with a Grubling). Restless after waking (immune to Sleep for 1 turn). Phase 1:
Lay Spores (spores on 2 cards, block 6 self), Crush 9, Shriek (Rally to all allies), Crush 9. At half
health she molts ("Molts!"): statuses cleansed, immune to Sleep from then on, phase 2 loop Ravage 13, Infest
(spores on 2 cards, block 10), Ravage 13.

Encounters (new, old ones kept): grub_pair, lone_host, spore_nest, tick_nest, chitin_grub, warden_host,
spore_shell, brood_queen (boss). Difficulty ramps across `data/dungeon/abyss_map.tscn` with per-node encounter
overrides: n1 easy (guards grub_pair / lone_imp), n2 medium (tick_nest / chitin_grub), n4b hard (guard warden_host,
optional spore_shell; guards are per exit door, so a one-exit room has one guard), n6 final boss (brood_queen, also the final room's default boss encounter).

Every encounter got one extra enemy after the first playtest (owner: "combats seem a bit easy"; no balancing,
the owner plays it): abyss_duo + Murmur Moth, abyss_single + Warden Cyst ("Warded Husk"), abyss_trio + Grubling
("Abyss Quartet", 4 enemies), brood_queen + a second Grubling, chitin_grub + Grubling, grub_pair + Grubling ("Grub
Trio"), lone_host + Grubling, lone_imp + Murmur Moth, lone_moth + Grubling, moth_duo + Grubling, spore_nest +
Grubling, spore_shell + Grubling, tick_nest + Murmur Moth, warden_host + Alarm Tick. Ids stay, so map references
do not change.

### Difficulty targets

- Medium: between Vampire Crawlers (too easy) and Monster Train (hard).
- Fights take 3-5 turns, the boss 6-9.
- Early fights cost 10-20% of the witch's health, a guard about 30%, the boss about 50%.
- A wrong play costs about 5-8 HP, never the run.

### Reward affinity

Reward offers lean toward the dream schools already in the deck (`RewardPool.school_weight_per_card`), so a
build can come together in a short run.

## Non-Goals

- Summons (the boss lays Spores instead of spawning enemies).
- New card UI frames per school.
- Meta progression.
- Final balance numbers: the numbers above are a first pass, tuned later with the combat sims.
- Final enemy art: all enemies are placeholders.

## Success Metrics

- The engine rules (Sleep, Awakening, Charm, Wildcard, Once / Afterimage, Echo, held sequence cards, phase two,
  traits, reward affinity) are covered by unit tests on in-memory fixtures.
- The playthrough tests and `test_no_soft_lock` still reach the bakery.
- Combat sims land near the difficulty targets: fight length 3-5 turns (boss 6-9), health lost per fight in the
  ranges above, and each school can win a run.
- Playtests show different chain orders for different hands (the order is a decision, not forced).

## Open Questions

- Final numbers for cards, enemies and `CombatSettings.wake_bonus` (balance pass).
- Whether more Wildcards or a second link rule are needed if cost +1 still feels forced.

## Owner decisions

- Links stay cost +1 only, with Wildcard as the ladder reset.
- The builds are Lullaby / Sleepwalk / Lucid.
- Sugar is retired.
- Charmed enemies only retarget, they never guard the witch; a lone charmed enemy hurt itself until ADR `charm-breaks-on-the-turn-of-a-lone-enemy` (it now breaks free and attacks the witch).
- The starter deck swaps Warm Bun for Yawn.
- Enemies are parasite-infested spirits, placeholders for now.
- Aim the chain (option A, "everything follows"): cards target the aimed enemy, or all enemies with Sweep; every
  play may re-aim the whole replay, statuses included. Deep Slumber and Mass Somnambulism lost Sweep (cost 3, Sleep 2 /
  Charm 2); Sweep stays on Nightcap and Marionette Dance. The engine's other target rules stay for enemy actions.
