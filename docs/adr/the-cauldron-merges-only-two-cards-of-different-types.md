---
type: Architecture Decision Record
title: The cauldron merges only two cards of different types
description: The dungeon cauldron pairs two cards only when their colour roles (CardKindPalette.role_of) share no colour; Attack + Defense collides with Attack, Defense and itself; Legendary cards never go in; CardMerger.merge stays the loose recipe builder so saves rebuild
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-24T19:01:47Z
status: stable
lifecycle: accepted
deciders: []
---

# The cauldron merges only two cards of different types

## Status

Accepted. Amended by
[card-colours-show-utility-halves-and-linkers-are-their-own-pink-kind](card-colours-show-utility-halves-and-linkers-are-their-own-pink-kind.md):
only single-colour cards go in (no two-colour card, no Linker, no Legendary), still of different colours.

## Context

The owner (2026-12-24): the dungeon cauldron must require its two cards to come from different types (attack,
utility, Moonlight spender, ...). Until now any two accepted cards merged (`CardMerger.can_pair` only checked that each
card was a valid source), so two copies of the same attack made the strongest Legendary, and a merged Legendary could
be merged again.

## Decision

- **Type is the colour role.** A card's type for the cauldron is `CardKindPalette.role_of` (the colours its face is
  drawn with): Attack red, Defense blue, Attack + Defense red and blue, Spender yellow, Link pink, Utility purple (Curse,
  enemy-only, its own colour). Two cards pair only when they share **no** colour (`CardMerger.types_differ`), so Attack +
  Defense collides with Attack, with Defense and with another Attack + Defense.
- **No Legendary in the cauldron.** `CardMerger.can_merge_card` refuses Legendary cards (every merged card), besides
  tokens, Wildcard, Fits anywhere and dynamic cost.
- **The rule is node-free.** `CardMerger.can_pair` = both accepted and of different types; `CardMerger.has_valid_pair`
  scans a deck; `RunState.can_merge` uses it. `CauldronSession.is_pickable` lets a card in only when it pairs with the
  card in the other slot (with both slots empty every accepted card is pickable; a slotted card can always be taken
  out), `is_ready` re-checks the pair, `block_reason` names "Needs a different type".
- **`CardMerger.merge` stays loose.** It refuses only structural misfits (`is_valid_source`), so a saved recipe made
  under the older rules (same-type pair, a merged card merged again) still rebuilds on load; no save version bump.
- **UI.** Once a slot holds a card, colliding deck cards are dimmed, refuse clicks and say "Needs a different type" as
  the hover tooltip (mouse) or a bubble on long press (touch, `CardView.blocked_reason`). A deck with no valid pair
  shows "No two cards of different types to brew"; Brew stays disabled and Leave works.

## Consequences

- Fewer, more varied Legendaries; a deck of one colour cannot brew at all.
- Anything that merges on the player's behalf (tests' `PlaythroughTest.brew`) picks a pair through `can_pair`; the
  debug menu and the sims never merge.
