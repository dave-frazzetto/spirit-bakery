---
type: Architecture Decision Record
title: A rarer monster is a small file over its base resolved into one runtime copy
description: EnemyVariantData points to a base EnemyData and sets only name, colour, size, strength in percent and drop; resolved() builds one cached EnemyData copy with scaled damage and block, so combat and rooms need no second kind of monster
tags: []
generated:
  by: arkouda/0.8.0
  at: 2027-01-02T10:00:36Z
status: stable
lifecycle: accepted
deciders: []
---

# A rarer monster is a small file over its base resolved into one runtime copy

## Status

Accepted (PRD `ingredients-from-monsters`, Trello 177).

## Context

Some monsters have rarer versions: the same fight, but stronger, in another colour, 20% bigger and with a rarer ingredient. The owner
wants such a version to be a small file that points to its base, edited in the Inspector. Shared Resources may not change at
runtime, and the fight engine, the intents and the rooms all read `EnemyData`.

## Decision

- `EnemyVariantData` (`data/enemies/variants/*.tres`) holds the base, a name, a placeholder colour, a size, health, damage and
  block in percent of the base, and its drop. It does not extend `EnemyData`, so the Inspector shows nothing that would be ignored.
- `resolved()` builds an `EnemyData`: a copy of the base with the overrides, and copies of its actions and on-death effects in
  which only damage and block are scaled (`EnemyActionData.strengthened`, `CardEffect.strengthened`). Statuses, healing,
  Swell, shields and spawned monsters stay as in the base. The base and its files are never written to.
- It is built once per variant and then always the same object, because a fight tells copies of one monster by their `EnemyData`.
- Combat and rooms only ever see `EnemyData`. Encounter files hold base monsters only; who places a variant builds the encounter
  at runtime.
- Variants are found by reading their folder. The base does not list them (two files that point at each other do not load well).

Rejected: a full `EnemyData` copy per variant (every change to the base has to be made three times); multipliers on the combatant in the
fight (intents, tooltips, previews and sims would each have to apply them); inherited `EnemyData` with "unset" values (the Inspector
cannot show what is unset).

## Consequences

- A change to a base monster changes its variants.
- A new effect that hits or blocks must override `strengthened`, or its number stays that of the base.
- An action of a monster with variants may not have a hand-written `description`: it would state the base's numbers. A test checks it.
- Drawn art ignores the placeholder colour, so a variant of a drawn monster is only bigger until it has its own drawing.
