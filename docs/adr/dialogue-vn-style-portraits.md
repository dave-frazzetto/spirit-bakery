---
type: Architecture Decision Record
title: Dialogic visual-novel style as runtime default with placeholder portraits
description: A custom DialogicStyle (wide bottom text bar, portraits at the sides, KEEP size mode) is made the default at runtime by DialogueManager; characters use an ArtView-based placeholder portrait scene.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T13:49:18Z
status: stable
lifecycle: accepted
deciders: []
---

# Dialogic visual-novel style as runtime default with placeholder portraits

## Status

Accepted

## Context

Dialogic's default layout shows a small text box and scales portraits to the full container height, which does not give the SDD 6.1 visual-novel overlay. Dialogic switches back to the default style between lines (its base style is reset when a timeline starts), so loading a custom style once with `load_style` is not enough, and project.godot is shared and must not be edited.

## Decision

`features/dialogue/styles/spirit_vn_style.tres` is a DialogicStyle (wide bottom text bar, portrait layer in KEEP size mode so portraits stay at their native size at the screen sides). `DialogueManager._ready` sets `ProjectSettings` `dialogic/layout/default_style` to it at runtime. Characters (`.dch`) use `features/dialogue/portraits/placeholder_portrait.tscn`, a DialogicPortrait that draws an ArtView block (label, colour and texture are export overrides in the .dch), and timelines `join` characters at `leftmost`/`rightmost`/`center`. `DialogueManager.play` also waits for a timeline it replaces to finish ending before starting the next, because Dialogic ends timelines asynchronously.

## Consequences

Real portrait art later means setting `texture` in each character's portrait overrides. The runtime default-style setting is a small hidden coupling to Dialogic internals (one line, documented in DialogueManager). Skipping within the first frames of a character join can still hit a Dialogic race (portrait loading while the layout is removed), which is not seen in normal play.
