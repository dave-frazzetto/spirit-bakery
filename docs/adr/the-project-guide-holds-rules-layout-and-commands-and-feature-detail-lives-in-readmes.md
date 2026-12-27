---
type: Architecture Decision Record
title: CLAUDE.md holds rules, layout and commands; feature detail lives in each feature's README
description: The project guide is kept near 20 KB; feature detail moves to the README beside the code, which is read before changing it and updated in the same PR.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-27T15:30:52Z
status: stable
lifecycle: accepted
deciders: []
---

# CLAUDE.md holds rules, layout and commands; feature detail lives in each feature's README

## Status

Accepted

## Context

`CLAUDE.md` had grown to 87 KB and is loaded in full by every Claude session and subagent. Most of it was feature detail
written as very long lines, edited by nearly every pull request, which caused most merge conflicts (Trello #136).

## Decision

- `CLAUDE.md` holds what a developer must know before touching any code: rules, the folder layout, the commands and a
  short summary of the game loop. It stays near 20 KB.
- Feature detail lives beside the code: `features/<name>/README.md`, `core/README.md`, `data/README.md`,
  `tools/README.md`. The cross-feature loop and rules are in `docs/game-loop.md`.
- Before changing a feature, read its README, and update that README in the same pull request.
- `CLAUDE.md` is edited only when a rule, a command or the folder layout changes.
- Text in these files uses short bullets, so two changes rarely touch the same line.

## Consequences

- A session loads much less context at the start and has to open the README of what it changes.
- Feature detail can only be found through the links, so a new module needs a README and a row in the module table.
- The older long lines inside the combat and dungeon READMEs are left as they are.
