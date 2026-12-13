---
type: Architecture Decision Record
title: Enemy intents as per-effect icons forecast from the engine
description: IntentForecast turns an enemy's next action into one icon part per effect with its final number (damage through CombatEngine.intent_hit_damage, the one intent damage formula), recomputed from the live engine by the view; art from an IntentIconSet resource with CombatIcon placeholders; BadgeIcon is the shared icon + number + tooltip widget for intents now and statuses / traits later
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-13T12:01:34Z
status: stable
lifecycle: accepted
deciders: []
---

# Enemy intents as per-effect icons forecast from the engine

## Status

Accepted

## Context

SDD `6_dreams_card_pool` FR-30: an enemy's intent shows what its next action will do, one icon per effect with its final number, and a tooltip. The old intent box showed one icon and the action's name. The numbers must include the enemy's buffs and the witch's incoming modifiers, so statuses added later (Weak in slice 1, Frail in slice 3) change them without touching the view.

## Decision

- `IntentForecast` (`features/combat/logic/`, node-free, stateless) turns an `EnemyActionData` into one `Part` per effect: a kind, a final number, a colour and a rules text. Damage goes through `CombatEngine.intent_hit_damage`, the one formula; `intent_damage` now sums it too.
- The view recomputes the parts from the live engine whenever it refreshes (an `INTENT_CHANGED` event and `_refresh_all`), so the witch's own plays and previews cannot leave stale numbers.
- Art comes from the `IntentIconSet` resource (`data/combat/intent_icon_set.tres`): a texture per kind, statuses by id with a buff / debuff fallback. Without a texture the kind is drawn as a `CombatIcon` placeholder shape in the set's colour.
- `BadgeIcon` (`features/combat/scenes/`) is the shared icon + number + tooltip widget. `IntentRow` lays out the intent's icons. Statuses (after slice 1) and traits (slice 3) are meant to reuse `BadgeIcon`; they still use the old label until migrated.
- The tooltip ("Next turn: <name>: <rules>") shows on hover, is ignored while dragging a card, and on touch comes from a long press or a tap on the icon with no hand card selected.

## Alternatives rejected

- A per-effect virtual on `CardEffect` that returns its forecast: touches every effect script that slice 1 is editing. It can be revisited in slice 3.
- Carrying the numbers on `INTENT_CHANGED` events: changes the engine and its events, and the numbers go stale after the witch's own plays.
- Re-implementing the damage maths in the view: it would drift from the engine as soon as a modifier is added.

## Consequences

- Statuses that change damage flow into the numbers with no view change.
- Mid-batch numbers can run ahead of the playback until `_refresh_all` at the end of the batch.
- Block numbers bypass any modifier until Frail exists (a comment marks the spot).
- `EnemyActionData.intent_icon` is removed (nothing used it); `intent` is now the fallback icon kind for an action with no effects, and the sound it plays.
- Statuses stay on the old label until they are migrated to `BadgeIcon`.
