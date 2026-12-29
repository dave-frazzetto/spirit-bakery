---
type: Architecture Decision Record
title: Moonlight meter is revealed once per save by a flag the dungeon host reads
description: The Moonlight meter is hidden until a once-per-save reveal in the first dungeon fight with a Moonlight card; the host decides the meter mode and passes it in the combat payload, the first level-up offer is a forced list, Obi explains it through a story trigger; no migration
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-18T10:49:13Z
status: stable
lifecycle: accepted
deciders: []
---

# Moonlight meter is revealed once per save by a flag the dungeon host reads

## Status

Accepted. Builds on `moonlight-is-a-meter-that-fills-per-resolution-and-spenders-pay-once-when-played`; replaces the "no Moonlight onboarding for now" line (PRD `new-moonlight-meter` FR-12). It relates to `abyss-edge-start-room-and-one-time-obi-onboarding`, whose once-per-game Obi lines it follows as a pattern; that ADR is not changed.

## Context

The Moonlight meter is a core mechanic since the new meter, but nothing introduces it: players ignore the meter and the spenders. The other mechanics are introduced by one-time Obi lines at the moment they matter. The meter needs the same, with three constraints: it must happen once per save, it must happen in a fight where the player can act on it (a deck holding a Moonlight card), and the combat scene must stay free of dungeon internals (a feature may use `core/` and `data/` only; combat also runs standalone in the Combat Test, tests and sims).

## Decision

- One story flag, `moonlight_meter_revealed` (`MoonlightOnboarding.FLAG`), set once the reveal has finished. Unset: the meter is hidden in every dungeon fight, the prologue included. Set: visible in every fight for good. Standalone combat (no host payload key) always shows it.
- A node-free rule class in `core/onboarding/` (`MoonlightOnboarding`: `is_done`, `mark_done`, `reset`, `deck_has_moonlight_card`, `meter_mode`, `fixed_offer_due`, `fixed_offer`) holds the rules. The dungeon host (`DungeonRun`) computes the mode (VISIBLE / HIDDEN / REVEAL) and passes it as a payload key of the combat request (`MoonlightOnboarding.KEY_METER`, absent = VISIBLE). Combat reads only that key and calls `mark_done()` when the reveal ends.
- REVEAL is chosen at the first non-prologue dungeon fight, flag unset, whose run deck holds a Moonlight card (a `spend_moonlight` gate or Moon-phase). The fight opens with the meter hidden and the hand dealt, input blocked; the meter grows upward with a sparkle trail (`data/combat/moonlight_reveal_settings.tres`), then Obi's lines play through a new story trigger, `moonlight_revealed`, fired by the combat scene with `StoryDirector.fire` like `sequence_linked` (beat `data/story/obi_moonlight_meter.tres`, condition run_mode is not prologue), then the glow settles and the player gets control. The flag is set only at the end, so quitting mid-reveal replays it on resume. The beat has no once flag of its own: the host fires the trigger once per save.
- Amended 2026-12-29 (Trello #160, owner): Obi's reveal lines no longer explain locking and freeing. That is taught when it first happens: the combat scene fires a second trigger, `moonlight_spent`, after the playback of a play that raised the `MOONLIGHT_LOCKED` total (the event also reports releases, so only a rise counts; an unpaid Spend card raises nothing). It comes after `sequence_linked` when one play does both, and before an auto-ended turn frees the room. The beat `obi_first_moonlight_spent` has its own once-per-save flag, `first_moonlight_spent_seen`, since the trigger fires on every payment.
- While the flag is unset, the first level-up offer of a run (`levels_offered == 0`) is a fixed list in designer data (`data/dungeon/moonlight_first_offer.tres`: Dream Shield, Moonstruck Glance, Alarm Clock; inactive cards filtered, an empty list falls back to the random offer), with no Skip and no Reroll: the player must take a card. It holds on every offer path (new offer, Keen Eye reroll, resume of a shown or pending offer, debug +1 level / +10 bones).
- No save version bump (flags are an open dictionary) and no migration. The debug menu's end game sets the flag; a Dungeon-tab button "Reset Moonlight onboarding" clears it (and the once flags of both beats).

## Rejected alternatives

- Deck-driven visibility (show the meter whenever the deck holds a Moonlight card): the meter would appear with no explanation the first time a card reaches the deck, and starter decks would show it from the start.
- A skippable offer: a player who skips never gets a Moonlight card, so the reveal never happens; a forced pick guarantees one in the deck.
- Obi's line at `FIGHT_STARTING`, before the combat screen exists: the lines would talk about a meter the player cannot see yet; the reveal must be played by the scene that owns the meter.
- Two flags (one for the offer, one for the reveal): they could disagree (offer taken, reveal never played); one flag, set when the reveal has played, makes both follow the same state.
- Migrating old saves (marking the flag for saves past some point): a prototype with breaking changes allowed; old saves simply see the onboarding once.

## Consequences

- Old saves see the onboarding once. Quitting mid-reveal replays it; a lost fight before the reveal replays it in the next fight.
- A run whose first offer is forced can never skip it, so tests and bots that skipped the first offer pick a card instead.
- The first-offer cards and the reveal tunables are data; the combat scene never reads dungeon state, only the payload key.
- The three offer cards keep their moon badge and "Spend N:" text, a teaser of the meter before it appears.
