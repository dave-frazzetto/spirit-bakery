---
type: Architecture Decision Record
title: One onboarding per day for spell book tabs, unlocked by calendar day
description: Spell book tabs unlock by day (2, 3, 4), at most one onboarding per day including Obi's recipe tour, tracked by a saved book_last_reveal_day.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-16T12:41:07Z
status: draft
lifecycle: proposed
deciders: []
---

# One onboarding per day for spell book tabs, unlocked by calendar day

## Status

Proposed

## Context

The spell book's Familiars, Upgrades and Hexes tabs should appear gradually (PRD spell-book-tab-onboarding). We needed a trigger for each reveal, and a way to keep onboardings from stacking, given Obi's text tour for Recipes already exists.

## Decision

Tabs unlock by calendar day (`GameState.day`): Familiars day 2, Upgrades day 3, Hexes day 4, tunable in `BakerySettings`. At most one onboarding happens per day: a tab is due when its day has come, the tab before it in ribbon order is revealed and no onboarding happened today. Obi's recipe tour counts as an onboarding and records today; when both could happen at one opening the tour wins and the reveal waits, and the rule is applied the same way the other direction. The day of the last onboarding is the saved int `GameState.book_last_reveal_day` (0 = never), `SaveFile.SAVE_VERSION` 4 to 5. Visibility is the revealed story flag; the rules are static functions in `core/day/book_tabs.gd` (`BookTabs`), the reveal animation lives in a small component under `features/bakery`.

## Consequences

A late-opening player gets one reveal per day, in order, so a long absence never dumps three tabs at once. The calendar is predictable for the designer and trivially testable on in-memory settings. Old saves need a version bump (breaking changes are acceptable in the prototype). Players who play fast see tabs only as days pass; sleeping is the pacing lever. Debug end-game reveals everything quietly.

Alternatives rejected:

- Bake count: couples the book to the night shift and stalls a player who skips baking.
- First-shop-event triggers: depends on cafe flow and varied timing, harder to test and to tune.
- Staggering several reveals at one opening: stacks onboardings and buries the new tab, which the one-per-day rule avoids.
