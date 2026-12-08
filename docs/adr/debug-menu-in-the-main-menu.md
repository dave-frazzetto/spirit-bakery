---
type: Architecture Decision Record
title: Debug menu in the main menu
description: A debug_menu feature with tabs per area (bakery, dungeon, cards, combat) mutates GameState directly; it is reachable from the main menu in every build and hosts the Combat Test entry.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-08T13:37:06Z
status: stable
lifecycle: accepted
deciders: []
---

# Debug menu in the main menu

## Status

Accepted

## Context

The bakery day loop is checked by hand, and reaching later states (Obols for upgrades, full pantry, later days) by
playing takes many days. Debug key shortcuts are hidden and do not scale to more areas.

## Decision

A `debug_menu` feature (scene id `debug_menu`) opened by a Debug button on the main menu, available in every build
during the prototype. It is a `TabContainer` with one tab per area (Bakery, Dungeon, Cards, Combat); each action is a
button that changes `GameState` directly or calls the shared `core/day` rules. A bottom bar starts a fresh game at the
bakery (skipping prologue and intro), goes to the bakery, or returns. The Combat Test entry moves from the main menu
into the Combat tab. New areas add a tab.

## Consequences

- Testers reach any state in a few clicks; features stay free of debug code.
- Shipping builds will need the button hidden later (a single check on the main menu).
