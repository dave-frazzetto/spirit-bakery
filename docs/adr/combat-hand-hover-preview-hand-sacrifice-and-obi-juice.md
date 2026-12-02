---
type: Architecture Decision Record
title: Combat hand hover preview, hand sacrifice and Obi sequence juice
description: Hovering a hand card runs the same play preview as dragging it over the sequence; right click or a skull button sacrifices it through the drag's engine action; Obi carries a copy of the sequence juice tiers.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-02T15:07:06Z
status: stable
lifecycle: accepted
deciders: []
---

# Combat hand hover preview, hand sacrifice and Obi sequence juice

## Status

Accepted

## Context

The quality-of-life SDD (`SDDs/5_quality_of_life.md`) asks for three combat UX changes: hovering a card in hand should
already say whether it extends or breaks the sequence (until now only dragging it over the sequence column did, through
`preview_play` and `preview_play_outcome` on an engine clone, ADR `static-mana-pool-flat-sacrifice-and-play-preview-on-a-clone`);
a hovered card can be sacrificed with a right click or a small skull button, while dropping it on the mana pool keeps
working; and Obi gets the same sequence-length VFX as the sequence column (`SequenceJuice`, ADR
`combat-juice-ability-sfx-and-sequence-vfx-tiers`). The drag controller already used a right click to cancel a drag.

## Decision

- One preview path: `CombatScene._show_play_preview(hand_index)` sets the sequence column hint and the outcome badges and
  returns the short verdict (STARTS / EXTENDS / BREAKS / UNAFFORDABLE). Dragging over the sequence column and hovering a hand
  card both call it; the hovered card also shows the verdict above itself. The hover preview runs only while the player
  can act and no drag is active (the drag owns the hints while it lasts); it clears when the hover ends and is re-shown
  after a playback batch or a drop if the pointer is still on a card.
- `HandCard` only reports: `hover_changed` and `sacrifice_requested` (right click on the card, or its skull button). The
  scene routes every sacrifice (drop on the mana pool, right click, skull) through `sacrifice_hand_card`, so the same
  `_can_act` / `CombatEngine.can_sacrifice` rules apply. The skull shows only while hovered and when sacrificing is allowed.
  Moving from the card onto its skull is not a hover end (CardView fires `mouse_exited` when the pointer enters a child
  that stops the mouse, so the hover is settled deferred from card-or-button).
- A right click that cancels a drag is consumed by the `DragController` (`set_input_as_handled`), so it never also
  sacrifices the card under the pointer.
- Obi gets its own instance of `sequence_juice.tscn` (thresholds copied from the column's juice), synced to the shown
  sequence length on `ENTRY_ADDED` / `SEQUENCE_BROKEN` / `SEQUENCE_CLEARED`. Standalone it wraps Obi's body (and Obi
  wobbles at the top tier, like the column's cards); in overlay mode it is a box (`overlay_obi_juice_size`) placed on
  `CombatStage.get_screen_anchor(FAMILIAR)` (standing on the anchor under the feet, or hanging under the anchor over the
  head). It reads the stage only; fighter placement and the camera stay the stage's business.

## Consequences

- No engine change: the rules and their tests are untouched; the scene gained test helpers (`hover_hand_card`,
  `request_sacrifice_from_hand`, `get_obi_juice`).
- Right click on a hand card is now a game action (sacrifice); it still cancels a drag in progress.
- The overlay box around Obi is a fixed pixel size, not the actor's projected bounds; if the camera zoom changes a lot the
  export may need a tweak (or the stage could later expose the actor's screen rect).
