---
type: Architecture Decision Record
title: The studio logo is its own first scene and the loading stays behind the boot notice
description: 'The StudioLogo scene is the main scene: it pans up the tower picture, fades to black and routes to the boot notice; the loading stays behind the notice, so the animation never stutters.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-28T15:30:20Z
status: stable
lifecycle: accepted
deciders: []
---

# The studio logo is its own first scene and the loading stays behind the boot notice

## Status

Accepted

## Context

The owner wants the logo of the studio, Fika Palace, before everything else: the camera starts at the foot of the tower
(`logo/fika_palace.png`, the owner's drawing), climbs slowly, then faster and faster, stops at the tea room, moves in on
the name, and the screen fades to black before the loading screen with the cauldron.

The first screen so far was the boot notice, and the game's one long loading (`BootWarmUp`) runs behind it. That loading
freezes frames, which a still notice hides and a moving camera would not.

## Decision

- `StudioLogo` (`core/ui/studio_logo/`) is a scene of its own and the project's main scene, with the id `studio_logo`.
  It routes to `boot_notice` when it ends; the boot notice comes out of black by itself.
- Nothing loads behind the logo. The loading stays behind the boot notice, unchanged.
- The camera move is data on the scene: seconds per step, a `Curve` for the climb, the two points of the picture the
  camera looks at, the zoom. The picture is placed from the screen size, so any screen shape works.
- A key, a click or a touch skips to the fade. "Disable camera movements" shows the picture still, on the name.
- Rejected: the logo as a layer of the boot notice with the loading running under it. It would save the seconds of the
  logo, but the loading's frozen frames would break the climb.

## Consequences

- Every launch is longer by the length of the logo (about 10 s, less when skipped).
- The logo has no menu and no home music: it is in `GameMenu.hidden_in_scenes` and in the music's silent scenes.
- It is not in the lists of `BootWarmUp`: it is over before the loading starts.
- Screenshot probes and tests are not slowed: they do not start from the main scene.
