---
type: Architecture Decision Record
title: Descending combination switched off
description: 'The owner removed sequencing on descending costs: allow_descending defaults to false; the combination stays as a switch.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T20:53:50Z
status: stable
lifecycle: accepted
deciders: []
---

# Descending combination switched off

## Status

Accepted

## Context

With free mixing (`sequence-combinations-link-each-card-to-the-previous-one`) a card could extend a sequence
by costing one step less than the previous one. The owner decided that descending must no longer sequence.

## Decision

`CombatSettings.allow_descending` defaults to `false`, so a card extends only by ascending (a step up), same
cost or same colour. The combination stays in code behind that switch, like the others. This changes only the
set of active combinations; the linking rule is unchanged.

## Consequences

- A cheaper card extends the sequence only when it has the previous card's colour.
- Descending can be playtested again by ticking `allow_descending` in `data/combat/combat_settings.tres`.
