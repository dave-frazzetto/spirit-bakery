---
type: Architecture Decision Record
title: The dungeon map runs top to bottom and scrolls
description: The overview map draws its levels top to bottom, two to three at a time in a ScrollContainer; it opens on the current room, the map travel scrolls with the witch's token, a touch drag scrolls and only a tap closes; positions are rebuilt from the seed, so saves do not change
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-29T16:28:38Z
status: stable
lifecycle: accepted
deciders: []
---

# The dungeon map runs top to bottom and scrolls

## Status

Accepted

## Context

The overview map drew its seven levels left to right in a fixed 1720x700 area, all at once. The owner wants the run to feel
like going deeper: the map drawn vertically, travelled from top to bottom, scrolled with the wheel on a computer and with a
finger on a phone (Trello #159). On touch the map closed on any press, which rules a drag out. The map and the trip between
rooms (`MapTravel`) share one view, and the doors in the rooms use the same node icon.

## Decision

- **Layout.** `DungeonMapData.position_of` puts level 1 at the top and each level 300 pixels lower, its nodes spread over a
  width of 1400. Icons are 190 pixels, so two to three levels fit. On a taller screen the rows stand further apart instead of
  more of them showing.
- **Scrolling is Godot's `ScrollContainer`** (wheel, trackpad, touch drag with coasting), its bar hidden, over the whole
  screen: the title and the hint lie on bands that hide the map under them.
- **The view is placed on opening only** (`DungeonOverview.open`): the current room stands where level 1 stands unscrolled.
  A refresh (`show_run`) never moves it. The map's end stops the scroll, so the last two levels stand lower.
- **The trip follows the token.** The token is a child of the scrolling map, so it cannot drift from the rooms while the
  scroll moves. The player cannot scroll during a trip.
- **Touch.** The view itself tells a tap from a drag (`TouchGesture`) and asks the host to close (`close_requested`) on a tap
  or on its Close button. A drag, a long press, a second finger, or a finger that stops a coasting map closes nothing.
- **Captions stand beside the icon**, as links run through the space above and below. Only the overview map asks for this
  (`MapNodeView.set_as_map_node`); door icons are unchanged.
- **Saves are unchanged.** A saved run holds the map's seed, not positions, so a resumed run gets the new layout. Neither
  `SaveFile.SAVE_VERSION` nor the generator's version is raised.

## Consequences

- The whole map is still known from the first room, but the final room is seen only by scrolling.
- `MapLines` states its own bounds: without them every link vanished once the map had scrolled (the engine seems not to count
  smoothed lines).
- More levels in the settings make the map longer, never tighter. More than three nodes on a level would need a wider map.
- While the map is open it takes all presses, so the HUD under it cannot be used through it.
