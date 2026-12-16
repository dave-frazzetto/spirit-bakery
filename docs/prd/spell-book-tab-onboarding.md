---
type: Product Requirements Document
title: Spell Book Tab Onboarding
description: The spell book starts with Recipes only; Familiars, Upgrades and Hexes tabs unfurl one per day from day 2, 3 and 4.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-16T12:41:07Z
status: draft
lifecycle: draft
owner: []
decisions:
  - one-onboarding-per-day-for-spell-book-tabs-unlocked-by-calendar-day
---

# Spell Book Tab Onboarding

## Status

Draft

## Problem

The spell book shows four sections (Recipes, Familiars, Upgrades, Hexes) from the first morning. A new player meets all four ribbons at once, before they have a reason to care about stars, upgrades or hexes. The book should teach itself one idea at a time.

## Approach

On a new game only Recipes shows. The other tabs are absent until a calendar day arrives, then unfurl from behind the page edge, one onboarding per day, and pulse until first clicked. Recipes keeps Obi's text tour, which counts as that day's onboarding.

## Requirements

- FR-1: A new game shows only the Recipes ribbon. Ribbon and page order is Recipes, Familiars, Upgrades, Hexes.
- FR-2: Unlock days are tunables in `BakerySettings`: `familiars_tab_day` = 2, `upgrades_tab_day` = 3, `hexes_tab_day` = 4.
- FR-3: A tab is due when `GameState.day` is at or past its unlock day, the tab before it in ribbon order is revealed, and no onboarding happened today.
- FR-4: At most one onboarding per day. Obi's recipe tour (flag `night_shift_tour_seen`) counts as an onboarding and records today; if both could happen at one opening the tour wins and the reveal waits for a later day. If a reveal happened today the tour also waits. The day of the last onboarding is saved as `GameState.book_last_reveal_day` (0 = never).
- FR-5: A locked tab is fully absent: ribbon hidden, the other ribbons close up, page arrows, page turning and page counts skip its pages, and opening it by id does nothing.
- FR-6: A tab is visible if and only if its revealed story flag is set (`book_tab_familiars_revealed`, `book_tab_upgrades_revealed`, `book_tab_hexes_revealed`).
- FR-7: The reveal plays the first time the book opens while a tab is due, after the book's appear animation: the ribbon unfurls from behind the page edge (width 0 to full while fading in) with a sparkle trail, in about 1.5 to 2 seconds. Input is not blocked and the book stays on its page. The revealed flag and `book_last_reveal_day` are set when the reveal starts, so closing mid-reveal never replays it. Timings and colours are exports on a small reveal component.
- FR-8: A revealed tab glows softly on every book opening until the player first clicks it (flag `book_tab_<name>_visited`). Pulse settings are exports.
- FR-9: No text and no dialogs for the three tab reveals.
- FR-10: Debug menu: "End game at the bakery" reveals and marks visited every tab (all four show, no animation, no pulse); "Fresh game at the bakery" stays on day 1 with Recipes only; "Sleep now" walks through the reveals day by day.
- FR-11: The rules are node-free static functions over `GameState` in `core/day/` (`BookTabs`), unit tested on in-memory settings. `SaveFile.SAVE_VERSION` goes 4 to 5 for the new saved field.

## Non-Goals

- Text, dialogs or tutorials for Familiars, Upgrades and Hexes.
- Counting bakes, shop sessions or any play event to unlock tabs.
- Revealing several tabs at once or staggering them within one opening.
- Changing Obi's recipe tour look or content.

## Success Metrics

- A new game's first opening shows only Recipes; days 2, 3 and 4 each add exactly one tab (the player sleeps through days, never skips an onboarding slot permanently).
- A player who opens the book late gets one reveal per day, in order, never two in one day.
- Unit tests cover visibility, due order, one per day including the tour, predecessor requirement and debug reveal-all.

## Open Questions

None.
