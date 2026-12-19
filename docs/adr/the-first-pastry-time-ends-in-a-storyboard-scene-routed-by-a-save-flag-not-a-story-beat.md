---
type: Architecture Decision Record
title: The first pastry time ends in a storyboard scene routed by a save flag, not a story beat
description: The results screen routes once per save to the first_pastry_story scene (its own timeline over eight pencil sketches, like the intro) when the flag first_pastry_story_seen is unset; the flag is set when the scene opens, so Skip or a quit never replays it
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-19T20:51:41Z
status: stable
lifecycle: accepted
deciders: []
---

# The first pastry time ends in a storyboard scene routed by a save flag, not a story beat

## Status

Accepted

## Context

Narrative beat 4 (SDD "Narrative dialogue beats") plays after the results screen of the first pastry time: seventeen lines over eight pictures, in a scene of its own. Story beats (`data/story`) play a timeline as an overlay on the scene that fires them, which is not what this needs.

## Decision

`ShiftResultsScene.press_continue` goes to the new scene `first_pastry_story` when the save flag `first_pastry_story_seen` (`StoryFacts.FIRST_PASTRY_STORY_FLAG`) is unset, else to the bakery. The scene owns its timeline `beat_pastry_first_storyboard` like the intro, sets the flag when it opens (so Skip or a quit never replays it), registers with `SaveScenes` as `continue_as` the bakery, and hands off to the bakery. An abandoned shift never reaches the results screen, so it does not count. The debug end game and Jump to day (day 2+) set the flag. The pictures are drawn by `tools/art/storyboard/pastry.js` (`build_pastry.sh`), separate from the intro's, into `assets/art/story/first_pastry/`.

## Consequences

The night's pastries are applied and saved by the results screen before the scene opens, so a quit mid-scene loses nothing and Continue lands in the bakery. Which line plays is not data-driven for this beat (the timeline is named in the scene); the trade is accepted because it is one fixed scene, as the intro is.
