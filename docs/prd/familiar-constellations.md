---
type: Product Requirements Document
title: Familiar constellations
description: Each familiar has a star chart; Obi's first constellation, The Lantern, lets the witch spend Obols to light stars that permanently boost her in the dungeon (sacrificing cards for mana, max HP, heal after won fights, sequence damage, start block).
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
  - familiar-star-charts-as-data-and-witch-passives-through-the-combat-request
  - bakery-book-overlay-with-sections-and-a-stage
  - day-cycle-rules-in-core-day
  - debug-menu-in-the-main-menu
---

# Familiar constellations

## Status

Approved

## Problem

Obols, the permanent currency, only buy bakery upgrades (until ADR `familiar-stars-cost-obols`), so nothing earned at the bakery makes the next expedition
easier, and the spell book's Familiars section (PRD `spell-book-planning`, ADR `bakery-book-overlay-with-sections-and-a-stage`)
shows Obi with a placeholder chart and "Stars lit: 0/6". The bakery day loop listed Obi's constellation skill tree as a
later PRD (PRD `bakery-day-loop`, non-goals); this is it. A small, permanent progression for the witch closes the loop
bakery -> dungeon: sell pastries, light a star, fight a little stronger.

## Approach

Each familiar has a star chart: a root star shared by a few constellations branching out of it. Stars are lit with
Obols (ADR `familiar-stars-cost-obols`; a chart may set an ingredient currency instead), one at a time, along the lines of the chart; every lit star is a permanent bonus for the witch (Obi stays a
visual companion in combat). For Obi only the first constellation, The Lantern, is usable; the other two are shown
obfuscated with a hint, waiting for a later unlock. Charts and stars are designer data; the rules are node-free.

## Requirements

- FR-1 Every familiar may have a star chart (data): a root star, constellations (id, name, revealed, hint) and stars
  (id, name, description, cost in the chart's currency (Obols unless the chart sets an ingredient), required stars, constellation, position on the chart, effects). One `.tres` per
  star under `data/familiars/<familiar>/stars/`, one per constellation, one chart per familiar referenced by its
  `FamiliarData`. Unknown familiars have no chart.
- FR-2 Obi's chart: the root star (Obi's Heart: unlocks sacrificing a card for mana in dungeon fights; ADR `substance-lights-the-familiar-stars`) shared by three constellations. The Lantern (placeholder name) is
  revealed and usable; two more are obfuscated (faint, blurred star outlines, no lines, a hint each: "Stars that
  answer to the moon...", "A cold, patient light..."), cannot be lit and have no unlock rule yet.
- FR-3 The Lantern: branch A, from the root: +5 max HP -> Heal 2 HP after each won fight -> +10 max HP; branch B, from
  the root: sequences of 3+ cards deal x1.25 damage -> sequences of 5+ cards deal x1.5 damage -> start each fight with
  3 Block. Each star requires the previous one. Costs are placeholders (15 to 75 Obols) in the data.
- FR-4 A star can be lit only when every star it requires is lit, its constellation is revealed (the root always
  is), it is not lit yet and the Obols held cover its cost. Lighting spends the Obols at once, with no confirmation.
- FR-5 Lit stars are permanent for the game: no refund, no respec. New Game puts every star out.
- FR-6 Bonuses apply to the witch: the summed max HP bonus is added on top of the base max HP when a dungeon run
  starts; after every won fight of a run she heals the summed amount, capped at her max; while the current sequence
  holds at least N player cards her card damage on enemies is multiplied, and when several such stars are lit only the
  highest applicable multiplier applies (no stacking); she starts every dungeon fight with the summed Block. The
  damage preview of a dragged card includes the multiplier.
- FR-7 The prologue and the Combat Test ignore stars (fixed decks and health). The debug menu's "Set max HP" still sets
  the base max HP.
- FR-8 The spell book's Familiars section shows "Stars lit: N/M" from the real count (M = the root plus the stars of
  revealed constellations) and updates when a star is lit.
- FR-9 The debug menu has a Familiars tab: one toggle per litable star of Obi's chart (on: lit for free, requirements
  ignored; off: put out, no refund) and "Reset Obi's stars"; the status line shows the stars lit.
- FR-10 The star chart on the book's stage (`StarChartView`, one `StarButton` per star) shows the chart under the
  night sky: the revealed constellations' names and the Obol balance (coin icon) on top; lit stars bright gold with a glow and
  glowing lines between them; stars that can be lit now pulse; blocked stars are dim; the hidden constellations are
  faint blurred outlines with no lines, their hint near them, and take no input. Hovering a star (touch: a long press)
  shows its name, effect, cost and state (lit, can light, needs a connected lit star, not enough Obols). Clicking a
  lightable star lights it at once: it flares, the line from its parent glows in, the stars it opens start to pulse and
  the Obol count updates. Clicking any other star shakes it and says why.
- FR-11 Stars cost Obols (ADR `familiar-stars-cost-obols`; `StarChartData.currency` null). A chart may instead set an
  ingredient currency, then the cost is paid from the pantry and ingredients set aside by tonight's plan cannot be spent
  (only then does the chart show a "set aside" note). Substance is only for recipes (Substance Souffle).
- FR-12 Sacrificing a hand card for mana is locked in dungeon fights until Obi's Heart (the root star) is lit: no
  sacrifice button, dropping a card on the mana pool says it is locked, and the auto end turn does not count
  sacrifices. The prologue never has it; the Combat Test keeps it unlocked.

## Non-Goals

- Revealing the hidden constellations, other familiars' charts, bond levels (`GameState.familiars`).
- Bonuses for Obi in combat, or any combat stats for familiars.
- Refunds, respec or confirmation popups.
- Bonuses in the prologue or the Combat Test.
- Saving to disk; final art and balance (every cost and number is a placeholder).

## Success Metrics

- A player who sells pastries can light a Lantern star the same day and sees the bonus in the next expedition (more
  max HP, Block at the start, bigger numbers on long sequences).
- Lighting rules, sums and combat passives are covered by unit tests on in-memory fixtures; no test pins data values.

## Open Questions

- What reveals the two hidden constellations (bond level, a story beat, a dungeon find)?
- Final names, costs and numbers after a balance pass.
