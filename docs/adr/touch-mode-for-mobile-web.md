---
type: Architecture Decision Record
title: Touch mode for mobile web
description: Phones and tablets get a touch mode (InputMode autoload) that adds touch controls and replaces hover with long press; mouse and keyboard play is unchanged.
tags: [input, mobile, web, ui]
generated:
  by: arkouda/0.8.0
  at: 2026-12-03T14:26:33Z
status: stable
lifecycle: accepted
deciders: [owner]
---

# Touch mode for mobile web

## Status

Accepted

## Context

The game ships as a web build (GitHub Pages, ADR `web-release-to-github-pages-with-github-actions`) and must also be
playable in phone and tablet browsers. It was mouse and keyboard only: the dungeon walks on WASD and gathers on E,
Pastry Time bakes on SPACE and pauses on ESC, combat previews and keyword tooltips appear on hover, sacrifice has a
right click, recipes are added by double click. Godot already turns a touch into a left mouse click (emulate mouse from
touch), so buttons and drags worked, but nothing hover-, key- or right-click-based did. The owner's constraint: the
desktop experience must stay exactly as it is.

What other games do on touch (Slay the Spire mobile, Hearthstone, Balatro; mobile action games): a tap selects and
enlarges a card, a second deliberate gesture plays it (tap the target, or drag); a long press is the hover (inspect
the card, read the tooltip). Slay the Spire's most reported mobile problem is cards played by accident while trying to
read them, so inspecting must never play. Movement games put a floating stick under the left thumb and big action
buttons under the right.

## Decision

One global `InputMode` autoload (`core/autoload/input_mode.gd`) decides whether the player is on touch: on the web the
primary pointer is coarse (`matchMedia('(pointer: coarse)')`, phones and tablets; they stay in touch mode), natively
Android / iOS; a desktop with a touchscreen switches on a real touch and back on the next real mouse move. Overrides
for testing: `-- --touch` / `-- --no-touch`, or `?touch=1` / `?touch=0` in the web URL. Every touch behaviour is gated
on `InputMode.is_touch()`, so the mouse and keyboard code paths are unchanged.

- Hover becomes long press: `InputMode` finds the control drawn on top under a resting finger and calls its
  `touch_long_pressed(at)` (a `CardView` opens the full-screen `CardInspector`: the card at 2.5x with its keyword
  explanations) or shows its tooltip text in a `TouchTooltip` bubble. A long press, and the tap that closes the
  inspector, are consumed (`gesture_consumed()`): their release never also clicks. Gestures are classified by the
  node-free `TouchGesture` (tap, double tap, long press, drag; unit tested), timings in `data/ui/touch_settings.tres`.
- Combat: a tap selects a hand card (it grows 1.45x from its bottom edge, shows the link verdict, outcome preview and
  skull); with a card selected, a tap on the sequence column or an enemy plays it there, on the mana pool sacrifices
  it, anywhere else puts it back. Dragging works as with the mouse. The scene reads the finger itself and picks hand
  cards by where they are drawn (Godot picks overlapping controls by tree order, not z order).
- On-screen controls press the same Input Map actions as the keys (`TouchActionButton`), inside `TouchOnly`
  containers: the dungeon gets Godot 4.7's `VirtualJoystick` (left half, appears under the thumb), Map, Bag (later the top bar's bag button, ADR `the-dungeon-hud-counts-bones-and-ingredients-beside-the-meters-the-bag-is-the-inventory-button`) and a big
  Gather / Use button shown only while something is in reach (`RoomWorld.interaction_changed`); a tap anywhere closes
  the map (since the map scrolls, a drag does not: ADR `the-dungeon-map-runs-top-to-bottom-and-scrolls`). Pastry Time takes any finger anywhere as the rhythm press (the calibration absorbs touch latency) and gets a
  pause button. Recipes are added with one tap.
- Wording: `TouchText` swaps a label's text in touch mode; tour steps have `touch_line`; Obi's Pastry Time intro has a
  touch timeline (`obi_pastry_time_touch`).
- Web page (`web/head_include.html`, copied into the export preset by `scripts/sync_web_head.py`), phones and tablets
  only: no page zoom, scroll or long-press callout; a "turn your phone sideways" screen in portrait; full screen in
  landscape on the first tap (Android, iPad) and from a touch-only Full screen button on the main menu. iPhone Safari
  has no full-screen API: Add to Home Screen gives the game without the browser bars.
- Touch mode renders 3D at 0.75 scale (`TouchSettings.scaling_3d_scale`); ETC2/ASTC texture import is on so
  VRAM-compressed textures, if any are added, load on mobile GPUs.

Rejected: a separate mobile layout or UI scale (the 1920x1080 canvas scales uniformly, and a second layout doubles the
UI work); always-on touch controls (would change the desktop); Godot's `TouchScreenButton` (a Node2D: no anchors or
containers).

## Consequences

- Desktop play, its tests and its texts are unchanged; touch behaviour is opt-in per scene and lives next to the mouse
  code it mirrors.
- New hover-only information needs a touch path: a tooltip text (shown on long press) or a `touch_long_pressed`
  method; new key-only actions need a `TouchActionButton`; new instructions that name a key or a click need a
  `TouchText` (or a touch line).
- Small text stays small on a phone (the canvas is scaled to fit); the card inspector and the selected-card zoom are
  the readable views. A real UI scale pass for phones is still open.
- Verified in Chrome with phone emulation and real touch events on the exported web build; not yet on physical iOS
  and Android devices.
