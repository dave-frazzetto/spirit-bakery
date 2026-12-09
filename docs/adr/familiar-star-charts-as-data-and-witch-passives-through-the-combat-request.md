---
type: Architecture Decision Record
title: Familiar star charts as data and witch passives through the combat request
description: Star charts are StarData / ConstellationData / StarChartData resources under data/familiars; node-free StarChart and FamiliarModifiers in core/familiars sum lit stars from GameState.familiar_stars; the dungeon run applies max HP and heal, and passes start block and sequence damage to combat as CombatRequest.witch_passives, which the engine turns into start block and a permanent SequenceMightStatus.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-09T11:22:26Z
status: stable
lifecycle: accepted
deciders: []
---

# Familiar star charts as data and witch passives through the combat request

## Status

Accepted

## Context

PRD `familiar-constellations` adds star charts to familiars: stars bought with Obols that permanently boost the witch.
The bonuses touch three modules that must stay apart: the bakery (where stars are lit), the dungeon run (max HP, heal
after a won fight) and the combat engine (start Block, sequence damage). Features may only use `core/` and `data/`,
designers must tune stars without code, and the combat engine must stay node-free and its play preview runs on a
`clone()` (ADR `static-mana-pool-flat-sacrifice-and-play-preview-on-a-clone`). The bakery upgrades already solved the
same shape with `BakeryUpgrade` data, node-free `UpgradeShop` / `BakeryModifiers` in `core/day` (ADR
`day-cycle-rules-in-core-day`).

## Decision

- Data: `StarData` (id, name, description, cost, `requires`, `constellation`, `position` normalized to the chart
  (0..1, centre 0.5), typed effect fields `max_health_bonus`, `heal_after_won_fight`, `sequence_damage_min_length`,
  `sequence_damage_multiplier`, `start_block`), `ConstellationData` (id, name, `revealed`, `hint`) and `StarChartData`
  (`root_star`, constellations, stars) in `core/data_types`; `FamiliarData.star_chart`. One `.tres` per star and
  constellation under `data/familiars/<familiar>/`.
- State: `GameState.familiar_stars` (familiar id -> lit star ids), cleared by New Game, in `to_dict`; written only
  through `GameState.set_lit_stars`, which emits `EventBus.familiar_stars_changed(familiar_id)`.
- Rules: node-free static classes in `core/familiars`, mirroring `UpgradeShop` / `BakeryModifiers`. `StarChart`:
  pure `check(chart, lit, star_id, obols) -> Verdict` (OK, UNKNOWN, LIT, HIDDEN, LOCKED, TOO_POOR), `can_light`,
  `light` (spends Obols), debug `grant` / `unlight` / `reset`, counts. `FamiliarModifiers.from_lit(roster, lit)` /
  `current()` sums every lit star; sequence damage is kept as min length -> highest multiplier, and only the highest
  applicable multiplier ever applies. Tests inject a roster through `FamiliarModifiers.roster_override`.
- Dungeon: `RunState.start(..., mods)` adds the max HP bonus on top of `GameState.max_health` and keeps the
  modifiers for the run; `RunState.heal_after_won_fight()` heals after each won fight; `RunState.witch_passives()`
  fills the new `CombatRequest.witch_passives` (`WitchPassives`, `core/data_types`: `start_block`,
  `sequence_damage`). Only `DungeonRun` outside the prologue passes modifiers; the prologue and the Combat Test leave
  the passives null.
- Combat: `CombatEngine.witch_passives` (copied by `clone()`, so previews and bots see it). `start()` gives the witch a
  permanent `SequenceMightStatus` (`features/combat/statuses/`, template `CombatSettings.sequence_might` ->
  `data/statuses/sequence_might.tres`, tiers from the passives; recorded as `STATUS_APPLIED`); the first player turn
  adds the start Block after its block reset (`BLOCK_GAINED`), so it covers the first enemy turn. The engine hook is a
  new `StatusEffect.modify_sequence_damage(amount, sequence_cards)`, called by `Combatant.modify_outgoing` after the
  flat modifiers when `EffectContext.deal_damage` passes the player cards of the current sequence (only for the witch
  hitting someone else; her self-damage is not multiplied). The multiplied damage is rounded to the nearest integer.

## Consequences

- New star effects are a new typed field on `StarData`, summed in `FamiliarModifiers`, and read where the bonus
  applies; a new chart is data only.
- The witch's bonuses reach combat through one request field, so combat never reads `GameState` and the prologue /
  Combat Test stay unaffected by construction.
- The sequence multiplier is a visible witch status in combat and is included in the play preview, because statuses
  survive `Combatant.clone()` (its tiers are an exported field, copied by `duplicate()`).
- Max HP and heal are fixed when the run starts; lighting a star mid-run is impossible today (stars are lit at the
  bakery), so this is no limitation yet.
- Hidden constellations exist in the data (positions, hints) but no rule reveals them yet.
