---
type: Architecture Decision Record
title: One pause button at one place top right
description: The pause button is one shared PauseButton (80x72, 24 from the top, 36 from the right) owned by GameMenu, at the same place in every scene, and nothing stands under it; it also closes the menu; the dungeon HUD moves to the bottom corners and the top left stays free for quests
tags: []
generated:
  by: arkouda/0.8.0
  at: 2027-01-01T22:49:18Z
status: stable
lifecycle: accepted
deciders: []
---

# One pause button at one place top right

## Status

Accepted. Replaces the corner button with a position per scene of `game-menu-is-a-global-overlay-autoload`, and the top bar of
`the-dungeon-hud-counts-bones-and-ingredients-beside-the-meters-the-bag-is-the-inventory-button`; the rest of both stands.

## Context

The button that opens the game menu stood at a different place in each scene, because each HUD left room somewhere else. The owner
(Trello #200) wants it always the same size at exactly the same place, and the dungeon's overlay in the bottom corners.

## Decision

- `PauseButton` (`core/ui/pause_button/`) is 80x72, 24 from the top and 36 from the right. `GameMenu` owns the only instance; the
  main menu, debug menu, Grimoire, logo and boot notice have none.
- Nothing to read or press stands under it. Neighbours in that corner end 144 from the right edge.
- It stays while the menu is open and closes it again, also from Settings. The debug overlay has its own Back, so it hides there.
- In touch mode only its tap area grows, to `TouchSettings.hud_tap_min_size`.
- The save cauldron (`SaveIndicator`) shows right below it instead of in the bottom right corner, where the bag now is.
- **Dungeon:** EXP above health bottom left, bones and bag side by side bottom right, Deck left of the pause button. The top left
  stays empty: it is kept for quests. The bottom corners hide while a dialogue plays, since its box lies over them.
- **Cafe:** popularity and Obols top left, the status line with the guests bottom left, shift clock and Close shop left of the pause button. **Bakery:** the day HUD top left.

## Consequences

- A new scene plans its top right corner round the button. `tests/integration/test_pause_button.gd` walks the scenes and fails when
  something lies under it.
- On a phone the stick appears under the thumb over the meters, which take no touches; the action buttons stand above the bag.
