---
type: Architecture Decision Record
title: Onboarding is tagged with the mechanics it teaches from one catalogue
description: Every onboarding (story beat, tour, code onboarding) tags the mechanic ids it teaches; data/onboarding/catalogue.tres lists the mechanics with owner paths and the code onboardings marked in code; a mechanic change updates its tagged onboarding in the same PR
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-24T20:54:52Z
status: stable
lifecycle: accepted
deciders: []
---

# Onboarding is tagged with the mechanics it teaches from one catalogue

## Status

Accepted. Owner rule of 2026-12-24: "if we change mechanics that are onboarded, the onboarding needs to follow; mark and
link dialogues or UI systems that onboard so it's easy to keep track of what onboards what".

## Context

Onboarding is spread over several systems: story beats and their Dialogic timelines (`data/story`), guided tours
(`TourSteps` files in `data/`), the espresso ghost-hand demo, spell book tab reveals, glows and one-time reveals written
in code (the Moonlight meter's reveal, the first level-up reveal, the ingredient reveal). Nothing said which of them
teaches which rule, so the Moonlight reserve meter (ADR `moonlight-is-a-reserve-meter-with-locked-room-reset-on-every-break`)
shipped while Obi still explained the old meter.

## Decision

- One designer file, `data/onboarding/catalogue.tres` (`OnboardingCatalogue`), lists every onboarded MECHANIC
  (`MechanicData`: id, one-line summary, owner paths: the code and data files or folders that implement it) and every
  CODE ONBOARDING (`OnboardingEntry`: id, summary, `teaches`, owner paths, optional story flag): an onboarding that is
  neither a story beat nor a tour file.
- Every onboarding tags what it teaches with mechanic ids: `StoryBeat.teaches`, `TourSteps.teaches`,
  `OnboardingEntry.teaches`. A story beat that teaches no rule says so with `StoryBeat.story_only` (prologue lines,
  Obi's freed friend, the plain defeat line); a beat has exactly one of the two.
- A code onboarding's script carries the marker comment `# Onboarding: <id>` in one of its owner paths. Markers and
  entries must match both ways.
- `OnboardingIndex` (`core/onboarding/`, node-free) gathers beats (scanned from `data/story`), tours (every `TourSteps`
  `.tres` under `data/`, found by its header, no list) and the catalogue's entries. `test_onboarding_catalogue` checks:
  every onboarding is tagged (or story only), every tag is a catalogued mechanic, every owner path exists, markers and
  entries match. It names no mechanic, so tuning or rewording never breaks it.
- `tools/onboarding/report.tscn` prints mechanic -> onboardings (and the mechanics nobody teaches).
- Process rule (CLAUDE.md "Onboarding follows mechanics"): a change to an onboarded mechanic updates every onboarding
  tagged with its id in the same PR; new onboarding is tagged; the catalogue keeps owner paths current; the onboarding of
  a removed mechanic is removed.

## Consequences

- Before changing a rule, the report lists the lines, tours and reveals to rewrite.
- The owner paths are a pointer, not a proof: the test only checks they exist. A mechanic changed in a file that is not
  listed is still the author's responsibility; adding the file to the list is part of the change.
- Tooltips and keyword text are tagged only where they explain a rule (the Moonlight meter's tooltip, the keyword
  glossary, the sacrifice hints, the cauldron's instructions); ordinary labels are not onboarding.
- Dialogic timelines are linked through the beat that plays them; the intro and the first pastry storyboard are story
  scenes, not onboarding, and are not tagged.
