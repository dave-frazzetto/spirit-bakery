---
type: Product Requirements Document
title: Familiar constellations
description: Each familiar has a star chart; the player buys stars with Obols (a capped point currency) and spends them on Obi's first constellation, The Lantern, to light stars and rank them up (1 to 3 ranks), permanently boosting the witch in the dungeon (sacrificing cards for mana, max HP, heal after won fights, start block, bones, gathering, rerolls, Second Wind, Moonlight and damage bonuses, Obi's Paw); free respec in the bakery.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-09T11:22:26Z
status: stable
lifecycle: approved
owner: []
decisions:
  - substance-lights-the-familiar-stars
  - familiar-stars-cost-obols
  - familiar-stars-are-a-capped-point-currency-bought-with-obols
  - familiar-star-charts-as-data-and-witch-passives-through-the-combat-request
  - obi-s-star-effects-are-per-rank-stardata-fields-summed-into-witchpassives-per-run-state-lives-in-the-saved-runstate
  - obi-s-moonstruck-star-raises-the-moonlight-cap-per-fight-through-witchpassives
  - bakery-book-overlay-with-sections-and-a-stage
  - day-cycle-rules-in-core-day
  - debug-menu-in-the-main-menu
---

# Familiar constellations

## Status

Approved

## Problem

Obols, the permanent currency, only buy bakery upgrades (until the stars), so nothing earned at the bakery makes the next expedition
easier, and the spell book's Familiars section (PRD `spell-book-planning`, ADR `bakery-book-overlay-with-sections-and-a-stage`)
shows Obi with a placeholder chart and "Stars lit: 0/6". The bakery day loop listed Obi's constellation skill tree as a
later PRD (PRD `bakery-day-loop`, non-goals); this is it. A small, permanent progression for the witch closes the loop
bakery -> dungeon: sell pastries, light a star, fight a little stronger.

## Approach

Each familiar has a star chart: a root star shared by a few constellations branching out of it. The player buys stars
with Obols (a point currency with a rising price and a cap, ADR `familiar-stars-are-a-capped-point-currency-bought-with-obols`)
and spends each on a star of the chart along its lines: the first lights it, more add ranks; a respec is free. Every ranked star is a permanent bonus for the witch (Obi stays a
visual companion in combat). For Obi only the first constellation, The Lantern, is usable; the other two are shown
obfuscated with a hint, waiting for a later unlock. Charts and stars are designer data; the rules are node-free.

## Requirements

> Amended 2027-01-02 (PRD `ingredients-from-monsters`): Substance is no longer an item, so the second half of FR-11 no longer holds.

> Amended 2026-12-19 (ADR `dungeon-balance-targets-a-first-boss-win-around-day-6`): the chart is trimmed to Obi's Heart plus two branches of three stars, defense (Warm Wick, Kindly Glow, Shelter of Light) and attack (Desperation, Shellbreaker, Blaze); Bone Hoard, Lucky Basket, Keen Eye, Second Wind, Obi's Paw and the two unknown constellations are off the chart (their code stays). Per-rank values are retuned in the star files.

> Amended 2026-12-27 by ADR `obi-s-moonstruck-star-raises-the-moonlight-cap-per-fight-through-witchpassives`: Desperation becomes Moonstruck (same id): max Moonlight instead of low-health damage.

- FR-1 Every familiar may have a star chart (data): a root star, constellations (id, name, revealed, hint) and stars
  (id, name, max rank 1..3, required stars, constellation, position on the chart, effects per rank), and the chart's
  star price tunables (`star_base_price`, `star_price_step`, `cap_fraction`). One `.tres` per
  star under `data/familiars/<familiar>/stars/`, one per constellation, one chart per familiar referenced by its
  `FamiliarData`. Unknown familiars have no chart.
- FR-2 Obi's chart: the root star (Obi's Heart, 1 rank: unlocks sacrificing a card for mana in dungeon fights; ADR
  `substance-lights-the-familiar-stars`) shared by three constellations. The Lantern (placeholder name) is
  revealed and usable; two more are obfuscated (faint, blurred star outlines, no lines, a hint each: "Stars that
  answer to the moon...", "A cold, patient light..."), cannot be lit, have no unlock rule yet and do not count toward the cap.
- FR-3 The Lantern grows two single-line branches from Obi's Heart, each star requiring the previous one, each with 3
  ranks (37 ranks in all with the root: cap 22). Shelter branch (left): Warm Wick (+5 max HP per rank) -> Kindly Glow
  (heal 1 HP after each won fight per rank) -> Shelter of Light (1 Block at the start of each fight per rank) -> Bone
  Hoard (+1 bone per defeated enemy per rank; spawned enemies still give none) -> Lucky Basket (+1 ingredient on every
  press of a gathering spot per rank, added to the spot's first ingredient) -> Keen Eye (+1 free reroll per run per rank,
  one count shared by the Obi level-up card offers and the bone shop stock, a Reroll button on each) -> Second Wind
  (capstone: once per run a lethal hit leaves the witch at 30% / 40% / 50% of max HP by rank, rounded up, at least 1; saved
  with the run). Might branch (right): Moonstruck (+2 / +3 / +4 max Moonlight by rank, so
  the meter holds 8 / 9 / 10 in dungeon fights; the prologue and the Combat Test ignore it) -> Shellbreaker (+25% damage per rank to an enemy that has Block; shield charges are not pierced) ->
  Obi's Paw (1 use per fight per rank: click or tap Obi's paw button during the player's turn to arm it, the next card
  costs 0 mana but keeps its chain cost and links, Moon-phase Moonlight is still paid, click again to take it back, an
  armed use is lost when the fight ends; the counter shows the uses left and it glows while armed; the Combat Test can
  borrow it; bots and sims ignore it) -> Blaze (capstone: +1 Moonlight per rank at the start of every player turn).
  Shellbreaker's percent is a factor in the damage pipeline and shows in the card's "Damage now"
  tooltip. All values are per-rank fields of the star data (placeholders). The effects of the stars read from the run
  at its start, and the fight ones through the combat request's witch passives (ADR
  `obi-s-star-effects-are-per-rank-stardata-fields-summed-into-witchpassives-per-run-state-lives-in-the-saved-runstate`).
- FR-4 Stars are a point currency (ADR `familiar-stars-are-a-capped-point-currency-bought-with-obols`). Buying: the n-th
  star bought costs `star_base_price + star_price_step * (n - 1)` Obols (Obi: 20 + 4 per star, set by the economy sim), paid at once; at most
  `floor(cap_fraction * total ranks)` stars can be bought (0.6; the total counts the root and the stars of revealed
  constellations by max rank). The price depends only on the stars bought, never on a respec. Spending: one unspent star
  on a star lights it (rank 1) or adds a rank up to its max; a star can take a star only when every star it requires has
  rank 1 or more, its constellation is revealed and it is not at max rank. Spending is immediate, with no confirmation.
- FR-5 Respec is free: a two-press "Reset stars" button on the familiar's page, only in the bakery (never during a run),
  returns every spent star to the unspent pool (the stars bought and the price stay). New Game clears stars and ranks.
  The save keeps stars bought and the rank of each star (`SaveFile.SAVE_VERSION` 2; older saves are dropped).
- FR-6 Bonuses apply to the witch, each effect value times the star's rank (FR-3 lists the later stars): the summed max HP bonus is added on top of the
  base max HP when a dungeon run starts; after every won fight of a run she heals the summed amount, capped at her max;
  she starts every dungeon fight with the summed Block.
- FR-7 The prologue and the Combat Test ignore stars (fixed decks and health). The debug menu's "Set max HP" still sets
  the base max HP.
- FR-8 The spell book's Familiars section shows "Stars: U unspent · B / CAP owned" from the real counts and updates when
  a star is bought or spent.
- FR-9 The debug menu has a Familiars tab: a rank SpinBox (0 to max) per litable star of Obi's chart (free, requirements
  ignored, stars bought as needed), "+1 star (free)" and "Reset Obi's stars" (stars bought too); the status line shows
  stars bought / cap and spent. The end-game preset buys the cap and spends one rank at a time round the chart, so every branch is lit.
- FR-10 The star chart on the book's stage (`StarChartView`, one `StarButton` per star) shows the chart under the
  night sky: the revealed constellations' names and the Obol balance (coin icon) on top, then the header "Stars: U
  unspent · B / CAP owned" with the Buy button ("Buy a star (P Obols)", "All stars owned" at the cap, disabled when
  Obols are short) and the two-press Reset button. Ranked stars are bright gold with a glow and glowing lines between
  them; stars with several ranks show rank pips (filled or empty, for example ●●○); stars that can take a star now
  pulse; blocked stars are dim; the hidden constellations are faint blurred outlines with no lines, their hint near
  them, and take no input. Hovering a star (touch: a long press) shows its name, rank, the effect of the current rank
  and of the next one (in percentages where the effect is a percentage) and the state (click to spend, needs a lit
  star, no unspent star, fully ranked). Clicking a star that can take one spends it: it flares, the line from its
  parent glows in on first light and the stars it opens start to pulse. Clicking any other star shakes it and says why.
- FR-11 Obols buy stars; substance is only for recipes (Substance Souffle).
- FR-12 Sacrificing a hand card for mana is locked in dungeon fights until Obi's Heart (the root star) is lit: no
  sacrifice button, dropping a card on the mana pool says it is locked, and the auto end turn does not count
  sacrifices. The prologue never has it; the Combat Test keeps it unlocked.

## Non-Goals

- Revealing the hidden constellations, other familiars' charts, bond levels (`GameState.familiars`).
- Bonuses for Obi in combat, or any combat stats for familiars.
- Refunds of Obols, confirmation popups for spending a star (the respec has a two-press button).
- Bonuses in the prologue or the Combat Test.
- Final art and balance (every cost and number is a placeholder).

## Success Metrics

- A player who sells pastries can buy a star the same day, spend it on a Lantern star and see the bonus in the next
  expedition (more max HP, Block at the start).
- Buy, cap, spend and respec rules, per-rank sums and combat passives are covered by unit tests on in-memory fixtures; no test pins data values.

## Open Questions

- What reveals the two hidden constellations (bond level, a story beat, a dungeon find)?
- Final names, costs and numbers after a balance pass.
