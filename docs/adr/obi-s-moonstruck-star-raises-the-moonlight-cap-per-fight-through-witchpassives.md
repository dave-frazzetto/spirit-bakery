---
type: Architecture Decision Record
title: Obi's Moonstruck star raises the Moonlight cap per fight through WitchPassives
description: The star might_desperation is shown as Moonstruck and adds +2 / +3 / +4 max Moonlight by rank, replacing the low-health damage; the bonus travels through FamiliarModifiers and WitchPassives and CombatEngine.moonlight_cap() adds it to the settings cap
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-27T07:56:44Z
status: stable
lifecycle: accepted
deciders: []
---

# Obi's Moonstruck star raises the Moonlight cap per fight through WitchPassives

## Status

Accepted (owner decision, Trello card 129, 2026-12-27). Amends
`obi-s-star-effects-are-per-rank-stardata-fields-summed-into-witchpassives-per-run-state-lives-in-the-saved-runstate`
(Desperation is no longer a damage percent, a second star is not linear) and
`moonlight-locks-from-the-top-of-a-meter-of-6-and-spenders-cost-1-3-6-by-card-cost` (6 is the cap without the star).

## Context

The first star of Obi's attack branch gave damage while the witch was low on health. The owner wants it to give max
Moonlight instead: +2, then +1, then +1. The cap was one shared `CombatSettings` value, which a fight must never write to.

## Decision

- The star keeps its id `might_desperation`, so saved ranks and `star_buy_order` survive, and is shown as "Moonstruck".
- It adds +2 / +3 / +4 max Moonlight at rank 1 / 2 / 3: the meter holds 8 / 9 / 10 instead of 6. The values are data:
  `StarData.moonlight_cap_bonus` (rank 1) and `moonlight_cap_bonus_per_rank` (each next rank), the shape Second Wind has.
- The bonus travels per fight: `FamiliarModifiers`, `WitchPassives.moonlight_cap_bonus`, `CombatRequest.witch_passives`.
  `CombatEngine.moonlight_cap()` is the settings' cap plus the bonus (no cap stays no cap); the room left, the drag
  preview (an engine clone) and the meter view all read it.
- A rank changed during a run (debug menu) counts from the next fight; a fight already going keeps the cap it started with.
- The prologue (empty passives) and the Combat Test ignore it, like every star.
- Prices do not follow the star: a card asks 6 at most, and a cauldron merge is still held to the settings' cap.
- The low-health damage fields and their engine code stay, unused, like the other effects taken off the chart.
- Player text names no fixed cap (Obi's line, the glossary, the status); the meter and its tooltip show the real number.

Rejected: +2 per rank (cap 12, double the base), and writing the bonus into `CombatSettings` (a shared resource).

> Amended 2026-12-30 by ADR `internal-names-match-player-facing-names-and-renamed-saved-ids-are-mapped-on-load`: the id is `moonstruck`;
> saved ranks survive because the old id is mapped on load.

## Consequences

- With the star a Spend 6 no longer fills the whole ceiling, so a chain can hold two spenders.
- The attack branch loses its low-health damage. The measured win rates by day assume it, so they are out of date; no
  sim was run and nothing was retuned.
- The Card Lab's SCORE keeps counting a cap of 6, the case without the star.
- The star can be bought before the Moonlight meter has been revealed.
