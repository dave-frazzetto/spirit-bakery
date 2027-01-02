---
type: Architecture Decision Record
title: The main menu is a drawn night street in pieces at the pixel size of the UI
description: The main menu shows our own pixel drawing of the lit bakery in a night street, in pieces hung from the middle of the bottom edge at 4 screen pixels per pixel; a wider screen shows more street, a taller one more sky, nothing is stretched and no 3D runs behind it
tags: []
generated:
  by: arkouda/0.8.0
  at: 2027-01-02T03:35:57Z
status: stable
lifecycle: accepted
deciders: []
---

# The main menu is a drawn night street in pieces at the pixel size of the UI

## Status

Accepted

## Context

The main menu stood on labelled placeholder boxes with flat boxes of its own round the buttons. The owner (Trello #200) wants a pixel
art night street with the lit bakery behind it. The game fills any screen shape, so one picture of 1920x1080 would be stretched or cut.

## Decision

- The street is drawn by script (`tools/art/street/`), only in palette colours, as about a dozen pieces of one 480x270 picture: stars,
  dusk, moon, two rows of houses, ground, lit ground, bakery, smoke, window light, lamp and its halo.
- `features/main_menu/street/menu_street.tscn` hangs them from the middle of the bottom edge at 4 screen pixels per pixel, like the UI. Stars,
  dusk, houses and ground repeat sideways and the stars upwards: a wider screen shows more street, a taller one more sky. Nothing is ever stretched.
- The smoke and the two shop windows change a few times a second through one `Timer`. Nothing runs each frame and there is no 3D.
- The title is on a wooden sign and the buttons stand in a column on the left, so the bakery stays free. Debug keeps its corner.
- Every vivid colour is light, food, the roof or the awning; the other houses wear the muted ramps.

## Consequences

- Changing the street is changing the builder and running its `build.sh`; a place in the scene is the piece's rectangle in `PIECES`.
- The owner can swap any piece by saving over it, as long as its size stays.
- The repeat is wide enough for 32:9 and for a screen twice as tall as wide; beyond that the plain night colour shows.
- It draws fewer calls than the boxes did (26 instead of 33 in the web build) in the same time.
