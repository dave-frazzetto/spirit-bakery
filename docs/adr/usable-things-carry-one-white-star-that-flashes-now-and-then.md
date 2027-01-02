---
type: Architecture Decision Record
title: Usable things carry one white star that flashes now and then
description: Everything the witch can use in the dungeon (not in the bakery or the cafe) shows one small white star with a purple rim at its upper right; it flashes to full size with a pale purple glow every 1.6 to 3 s, goes out when the thing cannot be used, and white and purple now also mean friendly and usable. Exact pixels in concept_art/interaction_star.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-29T16:33:31Z
status: stable
lifecycle: accepted
deciders: []
---

# Usable things carry one white star that flashes now and then

## Status

Accepted. Extends `red-marks-the-parasite-and-danger-green-is-the-brew-purple-and-white-are-the-witch-s`.

Amended 2027-01-02 (Trello #166): the star is only for the dungeon. The bakery and the cafe lose theirs, doors included.

## Context

Nothing told the player from a distance what can be used (Trello #156): a gathering spot looked like the plants round it,
the sacrificial well like a decoration, and the prompt shows only within reach. The owner asked for one sign, the same
everywhere, unlike the round glows, and thought of a small star. Every vivid ramp already means something: yellow is light
and open gates, blue is Obi, green the brew, red the parasite and danger. The owner saw three strengths of a white star on the
three floors and chose the thicker one, with no glow at rest (2026-12-29).

## Decision

- **One star.** A four-pointed star, Witch white light, shaded in Witch purple light, with a Witch purple dark rim. The small one
  (9x9) always shows, without a glow. Every 1.6 to 3 s, each star at its own moment, it flashes for about 0.22 s to the
  full one (13x13) with a pale purple diamond glow in two hard steps.
- **The exact pixels** are in `concept_art/interaction_star/interaction_star.txt`; `tools/art/build_interaction_star.gd` draws the game's files
  from it. Nobody draws it anew.
- **White and purple are the witch's, and now also mean friendly and usable.** Nothing else in the world shows a white star.
- **One component:** `InteractionStar` (`core/world`), with one `InteractionStarSettings` (`data/world/interaction_star.tres`). It sits
  at the upper right of a drawing. It knows no feature: whoever owns the thing sets `usable`.
- **Where:** everything with an interact prompt in the dungeon (gathering spots, perk centrepieces, the shopkeeper, the well), and the
  pentagram while it says "Go home" (also as the boss's trap, `the-boss-is-summoned-by-pressing-the-pentagram`). Nothing in the bakery and the cafe (amended): the
  owner wants those rooms without stars, and their prompts within reach still say what can be used. Gates keep their yellow glow and have no star. Decorations, walk-in finds and guests have none.
- **It goes out** when the thing is used up or cannot be used now: an empty spot, a spent perk, a fed well. In a fight it leaves with the decorations and comes back after it.
- **It is not a `GlowSprite`.** Its glow lights up the thing it sits on, so it ignores the glow shield, and it stands high on a
  drawing, not at its foot.

## Consequences

- A new usable thing of the dungeon gets a star in the same change, and turns it off when it is spent.
- A fed well still answers, without a star: it means "there is
  something to do here".
- For a fifth of a second the glow may tint a character right behind it. That is the one exception to "no glow tints a
  character" of `glows-are-stepped-additive-sprites-that-skip-shielded-drawings`.
- The bakery's golden hints ("come here now") and coloured door plates stay: they say something else.
