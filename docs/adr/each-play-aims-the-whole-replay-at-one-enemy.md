---
type: Architecture Decision Record
title: Each play aims the whole replay at one enemy
description: Every play may aim at a living enemy and the whole replay (earlier cards and the new one, statuses included) hits it; the aim persists, starts on and falls back to the front enemy; Sweep still hits all, self effects stay on the witch; Deep Slumber and Mass Somnambulism lose Sweep
tags: [combat, cards, targeting, dream-deck]
generated:
  by: arkouda/0.8.0
  at: 2026-12-02T21:05:48Z
status: stable
lifecycle: accepted
deciders: [owner]
---

# Each play aims the whole replay at one enemy

## Status

Accepted. Refines [cards-target-the-front-enemy-or-every-enemy-with-sweep](cards-target-the-front-enemy-or-every-enemy-with-sweep.md):
"front enemy" there now means "the aimed enemy".

## Context

An hour earlier, cards were limited to the front enemy or every enemy with Sweep
([cards-target-the-front-enemy-or-every-enemy-with-sweep](cards-target-the-front-enemy-or-every-enemy-with-sweep.md)),
to keep combat snappy and each replay easy to predict. That left back-row support enemies (the Warden Cyst shielding
the enemy in front, healers, buffers) answerable only by grinding through the front enemy or by Sweep, a slog risk in
group fights. The owner proposed aiming the chain: since every play replays the whole sequence, let each play pick
where that replay lands.

## Decision

- **Aim.** Every time the player plays a card into the sequence they may aim the play at a living enemy (charmed
  ones included). The whole replay of that play (every earlier card resolving again, plus the new card) applies its
  enemy-targeted effects to the aimed enemy.
- **Everything follows (option A).** Statuses follow the aim too: a Lull at the front of the chain re-applies Sleep
  to each newly aimed enemy; any hit still wakes a sleeper with Awakening.
- **Persistence.** Not aiming (double click, drop on the sequence column, a self card played normally) keeps the
  current aim. The aim persists across plays and turns; the first aim is the front enemy. When the aimed enemy dies
  (also mid-replay) effects fall back to the front enemy, re-evaluated per effect, and the aim moves to the front
  enemy for later plays.
- **Sweep and self.** Sweep cards still hit every enemy. Self effects (block, heal, draw, mana, self-damage) fire on
  the witch with no aim needed; (superseded 2026-12-03, owner playtest feedback: only cards that hit a single enemy aim; self and Sweep cards show
  no arrow, play wherever they are released outside the hand and keep the aim; `aim_matters` follows the same rule).
- **Data.** Card data stays "front, self or Sweep": `CardData.target_rule` `OPPONENT_FRONT` now means "the aimed
  enemy" (data test `test_cards_target_only_the_aimed_enemy_or_sweep`). Enemy actions are unaffected and keep the
  engine's `Targeting` rules relative to their source.
- **API.** `CombatEngine.aim` (set to the front enemy at `start()`), `play_card(hand_index, target = null)` (refuses
  a dead enemy or the witch), `can_aim`, `aimed_enemy`, `aim_matters(card)`, `preview_play_outcome(i, target)` (aims
  the clone only). `EffectContext.resolve_targets` resolves `OPPONENT_FRONT` for a witch source to
  `engine.aimed_enemy()` per effect (Echo included). New event `CombatEvent.Type.AIM_CHANGED`, mirrored by
  `CombatViewState.aim`. `CombatAction` carries a `target`; `legal_actions()` adds aimed plays only when
  `aim_matters`. `CardEffect.uses_target()` marks effects that read a target.
- **Bots choose targets.** STRONG (`CombatPlanner`) searches aimed plays after plain plays and sacrifices, only when
  the aim matters, with the aim in its state key; GREEDY tries aiming the first play at each other enemy; RANDOM
  plays the action's target.
- **Card redesign.** Deep Slumber and Mass Somnambulism lose Sweep: rare, cost 3, Sleep 2 / Charm 2. Sweep stays on
  Nightcap and Marionette Dance.

Rejected alternatives:

- **Per-card targets** (each card in the chain keeps its own target): many targets to read per replay, the
  opposite of the snappy goal.
- **Statuses anchored to the first target (option B)**: damage and block follow the aim, Sleep and Charm stay where
  first played. More controlled, but an extra rule to learn and to show.
- **Sweep by default**: breaks the Lullaby lock (sleep everyone, forever), trivialises swarms and loses focus fire.
- **A Snipe keyword** (only some cards may aim): solves the back row on a few cards only and adds a keyword; aiming
  the chain is one rule for every card.

## Consequences

- More depth inside the chain: where to point each replay is a decision every play, and focus fire is free.
- Player power rises in group fights (an estimated 10-25%: no wasted damage, back-row support can be sniped); group
  encounters need a rebalance (more HP or stronger front attackers), done with bots that choose targets.
- Statuses spread: a front-of-chain Lull or Charm puts each newly aimed enemy to sleep or under charm; Awakening
  hits, Restless and Sleepless enemies cap it. The cost-4 Sweep control cards lost their reason and were redesigned.
- UI: dragging a card out of the hand shows a targeting arrow in one fixed colour from the card (which stays in
  its slot) to the pointer; over an enemy (including the dungeon overlay badges and actors) the arrowhead snaps
  to it and releasing aims the play there. A small chevron in the arrow colour marks the current aim, and the
  hover and drag preview (outcome badges, sequence column hint) is computed against the snapped enemy.
- Bots branch over play x target. STRONG searches in two passes (plain plays, then aimed plays on their own node
  budget, kept only when at least `aim_margin` better) and weighs enemy health by threat; a turn with two or more
  enemies costs up to about 2x. `search_aims=0` in the sims turns aiming off for comparisons.
