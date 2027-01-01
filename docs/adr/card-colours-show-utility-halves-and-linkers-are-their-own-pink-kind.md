---
type: Architecture Decision Record
title: Card colours show utility halves and Linkers are their own pink kind
description: A card that attacks or defends AND has a utility effect gets a purple half (red + purple, blue + purple; red + blue wins when all three); spenders stay yellow; link cards get the new kind LINKER and are always plain pink (over spender too); the kind label leaves the card face; Obi casts a Linker by what it does; the cauldron takes only single-colour cards (no two-colour card, no Linker, no Legendary) of different colours
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-24T20:24:32Z
status: stable
lifecycle: accepted
deciders: []
---

# Card colours show utility halves and Linkers are their own pink kind

## Status

Accepted. Amended by `dreams-cards-are-white-spell-pages-and-a-symbol-names-the-kind`, and on 2027-01-01 (Trello #196):
Recoil is defense, no longer utility.

## Context

The owner (2026-12-24): the kind tag at the bottom of a card (Attack, Defense, Utility) goes away; a utility card
combined with an attack or a defense shows both colours (red + purple, blue + purple); every link card becomes the kind
"linker" in the data and is always just pink, so it is easy to spot; double-colour cards cannot go in the cauldron
("they are already doubles"), nor can Linkers or Legendaries. Until now (PRD new-moonlight-meter FR-18, FR-19) only a
plain card that both hit and blocked had two halves, a spender won over a link card (R.E.M. was yellow), the kind name
was printed on the face and the cauldron took any two cards of different colour roles, Attack + Defense included.

## Decision

- **Utility, precisely.** An effect is utility (`CardEffect.is_utility`) when it does something without hurting the
  other side (`hurts_opponents`), protecting its own (`protects`) or dealing damage at all: draw, mana, Echo, made
  cards, discounts, Cleanse, stripping a Shield, and every status on an enemy or on the witch (Sleep, Tempt, Frail,
  Craving, attack bonus). Recoil is the exception: it protects, so it is defense. Drawbacks are not utility: `LoseBlockEffect` and self damage say no, and so does the
  spend gate itself (`SpendMoonlightEffect`). Heal is utility (it does not `protect`).
- **Colours (`CardKindPalette.role_of`, first match wins).**
  1. A link card (`CardData.Kind.LINKER`, or any of Moon-phase, Wildcard, dynamic cost, Fits anywhere:
     `CardData.is_link_card`) is plain pink, even when it spends (R.E.M. is now pink, no longer yellow).
  2. A spender is plain yellow, whatever else it does.
  3. Otherwise by its effects, at most two halves: attack + defense is red + blue (even with a utility effect too);
     attack + utility red + purple (`Role.ATTACK_UTILITY`); defense + utility blue + purple (`Role.DEFENSE_UTILITY`);
     one of them alone is its colour; a card that only hurts the witch (Spore) is the curse colour.
  The new roles are appended to `Role` (7, 8) so the face shader's numbers stay fixed; their art emblem is the attack or
  defense emblem. A merged (cauldron) card follows the same rule from its combined effects.
- **`CardData.Kind.LINKER`.** Every link card in `data/cards` (and `data/cards/hexed`) has `kind = LINKER`, and only
  link cards do: a data test derives it from the flags, and the card importer refuses a row that breaks it (the Card
  Lab's kind list offers "linker"). `CardKindPalette.name_of` says "Linker", `color_of` gives the link pink; the
  Grimoire's kind filter lists it.
- **No kind label on the face.** `CardView` drops its kind / rarity label (rarity shows in the frame's metal);
  `CardData.kind` stays in the data for the Grimoire, the importer and casts.
- **Obi casts a Linker by what it does (`CardData.cast_kind`).** Attack (the hop, the flight to the enemy, the attack
  sound) when an effect hurts an enemy, else Defense (the ward) when one protects, else Utility (the rise). Every
  other kind casts as itself. `SequenceEntry.kind()` returns the cast kind, so `CombatStage.play_cast`, `CastFx2D` /
  `CastFx3D`, `CardFlightPlan` and `CombatSfx` never see LINKER.
- **The cauldron takes single colours only (amends ADR the-cauldron-merges-only-two-cards-of-different-types).**
  `CardMerger.can_merge_card` refuses any two-colour card (red + blue, red + purple, blue + purple), any Linker (kind or
  role), any Legendary and curses, besides the structural misfits (tokens, Wildcard, Fits anywhere, dynamic cost). The
  two cards must still be of different colours (`types_differ`). A refused deck card is dimmed with its reason on hover
  / long press: "Already two colours", "Linkers cannot be brewed", "Legendary cards cannot be brewed"; a colliding one
  keeps "Needs a different type". `CardMerger.merge` stays loose, so old saved recipes still rebuild.

## Consequences

- A card's colours now say everything the old kind label said, and more (a utility rider shows); Linkers are easy to
  spot.
- Fewer cauldron inputs: two-colour cards and Linkers never brew. With single colours only, a deck that can brew always
  has a partner for any first pick, so the cauldron's "no partner left" line can no longer show.
- Same colour (the switched-off `SAME_KIND` combination) compares cast kinds, so a Linker links by what it does if it is
  ever switched back on.
- No save change: the kind is read from the card files; merged cards keep the first source's kind.
