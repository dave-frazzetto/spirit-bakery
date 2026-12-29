---
type: Architecture Decision Record
title: Story beats selected from data by a story director
description: Gameplay hosts announce a fixed list of story triggers with await StoryDirector.fire(trigger, context); a node-free BeatSelector picks StoryBeat resources from data/story by conditions, slot priority then specificity, and once records; the StoryDirector autoload plays them.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-04T22:49:13Z
status: stable
lifecycle: accepted
deciders: [owner]
---

# Story beats selected from data by a story director

## Status

Accepted

## Context

Narrative was hard-coded at its call sites: `DialogueManager.play(&"name")` plus ad-hoc once-flags in the dungeon host,
combat, the campfire, the shop, the bakery and Pastry Time. `DungeonRun` carried about 60 prologue references, most of
them narrative branches (arrival, ambush and defeat lines, a defeat fade, skipping the encounter intro and the sequence
tip). Every new line meant a new branch in gameplay code.

The research report "Trigger driven game narrative" (spirit-bakery-research) found that shipped games whose story is
driven by gameplay (Hades, Darkest Dungeon, Slay the Spire, Wildermyth, Valve's response rules, Fallen London
storylets, Yarn Spinner saliency) converge on one shape: gameplay code announces facts at a small fixed set of trigger
points; a selector picks content records from a data pool by conditions over run and meta state, a pick rule
(priority, then specificity: the record with the most matching conditions wins, with a no-condition default) and a
"seen" record; a director plays the chosen content. Narrative middleware (Dialogic here) decides what happens inside a
line, never when it runs.

## Decision

- **Triggers**: `core/narrative/story_triggers.gd` (`StoryTriggers`) lists every trigger id (`room_entered`,
  `fight_starting`, `fight_lost`, `fight_won`, `sequence_linked`, `campfire_rested`, `shop_opened`, `bakery_entered`,
  `planning_without_ingredients`, `pastry_time_started`) and the context keys (`run_mode`, `encounter`, `node_id`,
  `touch`), each documented with the host that fires it.
- **Data**: a `StoryBeat` Resource (`core/data_types/narrative/`) per beat in `data/story`: `trigger`, `conditions`
  (`BeatCondition`: `FlagCondition`, `ContextCondition`), `priority`, `slot`, `once` (NONE / RUN / SAVE), `once_flag`
  (the SAVE record, default `<id>_seen`, settable so existing flag names survive), `once_per` (a context key) and
  `actions` (`BeatAction`: `PlayTimelineAction`, `FadeAction`, `SetFlagAction`, `WaitAction`). One script per kind,
  like `CardEffect`; shared Resources are never changed at runtime. The library is every StoryBeat found by scanning
  `data/story` with `ResourceLoader.list_directory` (as the grimoire scans `data/cards`), so it works in exports.
- **Selector**: `BeatSelector` is node-free and pure. It keeps beats whose trigger matches, whose conditions all hold
  and whose once record (read through `StoryFacts`) is not set; each non-empty slot plays exactly one beat (highest
  priority, then most conditions, then id); additive beats all play, ordered by priority then id. Specificity is the
  condition count, so a prologue beat with `run_mode == prologue` overrides the default defeat line with no code hook.
- **Director**: the `StoryDirector` autoload (`core/autoload/story_director.gd`, after `DialogueManager`). Hosts call
  `await StoryDirector.fire(StoryTriggers.X, context)`; it returns when the selected beats are done, at once when none
  match. Once records are set when a beat starts (SAVE: a GameState story flag; RUN: a set cleared on
  `EventBus.run_started`). A fire that arrives while beats play is queued (FIFO). `cancel()` ends the dialogue and drops
  the queue (prologue Skip). It emits `EventBus.story_beat_started` / `story_beat_finished`. It owns a black fade
  overlay on canvas layer 15, cleared on every scene change; the Dialogic style's base layer is set to canvas layer 20
  so dialogue draws over it, and the prologue / intro Skip and flashback layers stay at 50. It never pauses the game:
  hosts keep their own state (DungeonRun's DIALOGUE state, the bakery's input blocker) around the await.
- **An explicit `fire()` call, not a pure EventBus subscription.** The research proposed a director listening on
  EventBus facts. Hosts here must wait for the narrative before going on (fade and line before going home, Obi's tip
  before the enemy turn, Obi's intro before the warm-up), which a fire-and-forget signal cannot express; an awaited call
  keeps that order in one line. The fixed trigger list in `StoryTriggers` keeps every announcing site greppable, which
  answers the usual event-bus cost of hidden listeners. The director still reports on the EventBus for listeners.
- **Why an autoload** (exception to "prefer injecting"): beats fire from five features (dungeon, combat, perks, bakery,
  Pastry Time), must queue against each other, keep run records across scene switches and own a fade that outlives a
  scene. That is a genuinely global, scene-independent service, like `DialogueManager`, which it drives.
- **Combat** gets the story context in its payload (`CombatScene.KEY_STORY_CONTEXT`); without it (tests, combat test,
  debug) combat fires nothing.
- Not beats: the intro scene's own `intro` timeline (it is the scene's content, not a triggered moment) and the night
  shift tour (TourSteps).

## Consequences

- Gameplay code never names a timeline: `grep "DialogueManager.play" features core` finds only the intro scene and the
  director. A new line, an override or a once-rule is a `.tres`; a new kind of moment is one trigger constant plus one
  `fire()` call.
- Removed: `EncounterData.intro_timeline`, `PrologueSettings.arrival_timeline` / `ambush_timeline` /
  `defeat_timeline` / `defeat_fade_seconds`, `DungeonRun.defeat_timeline` and its DefeatLayer, `CombatScene`'s
  `KEY_SEQUENCE_TIP` and `sequence_tip_*` exports, the campfire's `rest_timeline`, the shop's `greeting_timeline` and
  `RunState.shop_greeted`. Existing story flag names (`obi_strange_creature_seen`, `first_sequence_seen`,
  `bakery_nudge_seen`) are kept as `once_flag`s, so saved flags keep working.
- The RUN scope lives in the director, cleared on `run_started`; a run handed in through a payload (tests) does not
  clear it. The shop greeting uses it (since 2026-12-29 once per run, in a slot with a lower-priority "…" beat, no longer
  per `node_id`).
- Unit tests cover the selector on in-memory beats; a data test checks the library's invariants (ids, triggers,
  context keys, timelines exist, slot rivals differ in priority or specificity). Flow tests derive expected lines from
  the library instead of naming timelines.
- A fire that selects no beat returns at once instead of queueing, so a stuck beat can only hold up the host that
  fired it, never hosts whose triggers play nothing (as before this change).
- `StoryDirector` lives in `core/` but calls the `DialogueManager` autoload, which lives in `features/dialogue`. That
  is accepted: autoloads are global services, and the director only uses its public `play` / `skip` API.
- Fades and waits are settled when the scene changes, which the router signals after the new scene's `_ready`, so
  beats fired from a `_ready` must not rely on them (documented in `data/story/README.md`).
- Deferred, as the research advised: an expression language for conditions, counters, weighted or least-recently-seen
  picks, interrupting a playing beat, an editor plugin.
