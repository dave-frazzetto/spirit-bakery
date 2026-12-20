---
type: Architecture Decision Record
title: Status badges use the status's own icon texture, with no placeholder fallback
description: StatusEffect gets an icon texture that replaces placeholder_color; the status row and the intent forecast draw it, and every status ships a generated flat PNG icon
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-20T16:00:00Z
status: stable
lifecycle: accepted
deciders: []
---

# Status badges use the status's own icon texture, with no placeholder fallback

## Status

Accepted.

## Context

A status badge was a coloured orb drawn in code from `StatusEffect.placeholder_color`, or a texture looked up in the
`IntentIconSet` by the status id. Real art had nowhere obvious to go, and the two paths (a colour on the status, a
texture on a shared set) overlapped.

## Decision

- `StatusEffect.icon: Texture2D` replaces `placeholder_color`. The status row (`CombatantView`) and an intent part that
  applies a status (`IntentForecast.Part.texture`) draw it; `IntentRow` prefers a part's own texture over the icon set.
- There is no drawn-shape fallback for a status. Every `.tres` in `data/statuses/` points at `assets/art/statuses/<id>.png`,
  and `test_status_icons` fails when one has no icon.
- The starting art is a flat, plain set drawn by `tools/art/build_status_icons.gd` (picked by the owner from several rounds of
  options: solid colours, one thick dark outline, no shading or glints): frail a cracked shield with a snapped sword, poison a
  skull bottle, sleep three Zs, rally a sword with chevrons, recoil a spiked shield, tempted a "confused sword" (a tilted sword
  over a big spiral) and craving its stronger self (gold horned guard, "more" badge). Moonlight keeps the plain orb: it is a meter
  and its badge is never drawn in a fight. The script keeps existing PNGs unless run with `-- --force`. Replacing a PNG replaces
  the art with no code change.
- `IntentIconSet` keeps its role for intent kinds and trait badges (attack, block, shield, on-death...); the `frail` and
  `poison` colour entries are removed.

## Consequences

- Other placeholder colours (enemies, ingredients, cards) are untouched; this covers statuses only.
- A new status must ship an icon (the test enforces it), so it can no longer appear as an unexplained grey orb.
