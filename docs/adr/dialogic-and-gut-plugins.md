---
type: Architecture Decision Record
title: Dialogic 2 and GUT as pinned third-party plugins
description: Vendor Dialogic 2.0-alpha-20 and GUT 9.7.1 in addons/; scenes call timelines by name through DialogueManager, never Dialogic directly.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-11-30T13:02:08Z
status: stable
lifecycle: accepted
deciders: []
---

# Dialogic 2 and GUT as pinned third-party plugins

## Status

Accepted

## Context

The SDD requires Dialogic for narrative and GUT for tests. The project runs on Godot 4.7.2.

## Decision

- Vendor Dialogic 2.0-alpha-20 (supports Godot 4.5+, fixes for 4.7) and GUT 9.7.1 in `addons/`, enabled in `project.godot`; Dialogic's `Dialogic` autoload is registered there too.
- Timelines are `features/dialogue/timelines/<name>.dtl`; characters are `features/dialogue/characters/*.dch`, registered in `dialogic/directories/dch_directory`.
- Scenes only call `await DialogueManager.play(&"name")`. `DialogueManager.skip_all` makes dialogue instant for automated tests.
- Tests run headless with `tests/run_tests.sh` (GUT command line, `.gutconfig.json`).

## Consequences

Dialogic is alpha software; upgrading may break saved state or layouts, so upgrades are deliberate. Verified that Dialogic starts, advances with `dialogic_default_action` and ends headless.
