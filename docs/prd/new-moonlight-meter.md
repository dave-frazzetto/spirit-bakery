---
type: Product Requirements Document
title: New Moonlight meter
description: Moonlight becomes a reserve meter that fills by 1 per card resolution (cap 6 free plus locked; a break frees the locked room and keeps the free Moonlight; empties at end of turn); spenders pay once when played, stay lit or unlit, and keep the paid effect on every replay; no generator cards; card colours by role
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-17T20:05:20Z
status: stable
lifecycle: shipped
owner: []
decisions:
  - moonlight-is-a-meter-that-fills-per-resolution-and-spenders-pay-once-when-played
  - moonlight-meter-is-revealed-once-per-save-by-a-flag-the-dungeon-host-reads
  - moonlight-is-a-reserve-meter-with-locked-room-reset-on-every-break
  - moonlight-break-frees-the-locked-room-and-keeps-the-free-moonlight
---

# New Moonlight meter

## Status

Shipped in four slices, each merged to `main`. Source: the SDD "New Moonlight Meter" (2026-12-17, linked from the Trello card "new
Moonlight Meter") plus a grilling with the owner the same evening. Where this PRD and the SDD differ, this PRD wins; where
it and `moonlight-currency` differ, this PRD wins.

Amended 2026-12-24 by the reserve meter (Trello card 91, ADR
`moonlight-is-a-reserve-meter-with-locked-room-reset-on-every-break`): FR-3, FR-4, FR-9, FR-10, FR-20, FR-22..FR-24 below
now read as the reserve meter, cap 6 (was 10; ADR `moonlight-locks-from-the-top-of-a-meter-of-6-and-spenders-cost-1-3-6-by-card-cost`, which also replaces the card prices of FR-15 and FR-16).

Amended again 2026-12-24 by the owner's correction (ADR
`moonlight-break-frees-the-locked-room-and-keeps-the-free-moonlight`): a break no longer restarts the meter. It frees the
locked room and keeps the free Moonlight; only the end of the turn empties the meter. FR-1, FR-3, FR-4, FR-12, FR-23,
FR-24 below read that way.

## Problem

The game teaches chaining cards by cost while reading the enemy's intent. The Moonlight pool was a fourth thing to track:
every card resolves again on every replay, so nobody could follow how much was made, how much was spent and whether a
spender could pay. Players ignored it.

## Approach

Moonlight is a meter that fills by itself as cards resolve: the score of how well the turn was sequenced. Spenders pay
from it once, when played, and light up.

## Requirements

### Rules

- FR-1 Each resolution of a player card in the sequence adds 1 to the meter: its first play and every replay, including
  extra resolutions caused by Full Moon or Channel. A chain of 3 gives 6 over the turn, a full meter; 4 loose cards end the turn on 4
  (a break keeps the free Moonlight). Enemy
  actions and sacrificed cards add nothing. An Ethereal card adds 1 on its single resolution.
- FR-2 The gain comes after all the effects of that resolution (pay first, then +1), so the meter climbs card by card.
- FR-3 Cap 6 (`CombatSettings.moonlight_cap`; Obi's Moonstruck star makes it 8 / 9 / 10 for a dungeon fight, ADR
  `obi-s-moonstruck-star-raises-the-moonlight-cap-per-fight-through-witchpassives`), FREE plus LOCKED: a gain with no room left is lost. A sequence break
  frees the locked room (its cards leave the sequence; nothing is given back) and KEEPS the free Moonlight, before the
  breaking card enters, which then adds its +1; only the end of the witch's turn empties the meter. A card leaving the sequence frees the room it locked (its Moonlight is not
  given back).
- FR-4 A spender pays once, when it is played (before the replay; ADR `moonlight-spenders-pay-when-played`),
  automatically, from FREE Moonlight as shown: enough = the cost moves from free to locked and the entry is lit; the
  locked Moonlight stays locked while the card is in the sequence (it takes up room, it never pays again); not enough =
  it is unlit, nothing is locked, the sequence is not broken. A spender that breaks the sequence pays from the kept free Moonlight like any spender. The state is
  stored on the sequence entry and never recomputed.
- FR-5 Every replay of a lit entry fires the paid effects (`if_paid`, `paid_bonus`) without paying again. Replays of an
  unlit entry play only the base effects and never retry.
- FR-6 A spender always pays when it can, even when the paid effect would change nothing right now. (The old "worth
  paying" / idle gate check goes: an unpaid card would stay unlit for good.)
- FR-7 Two shapes, fixed costs only: a pure spender (does nothing unless paid, fizzles) and a base plus bonus spender.
  Spend All, the SPENT counter and repeating spenders do not exist.
- FR-8 Damage and block never read the meter, and no card condition does either (`NO_MOONLIGHT` goes).
- FR-9 Linking is unchanged. Moon-phase works as before, paid from the meter: the next card pays the Moon-phase cost once,
  before the replay starts and only when Moon-phase is its sole link, so it can leave a spender short; the payment is
  locked on the Moon-phase card's entry like a spender's. Short = the link fails and the sequence breaks at that spot.
- FR-10 A cauldron card merged from two spenders has ONE spend gate, first in its effects, whose cost is the sum of both
  (at most the cap, 6). Lit = the paid effects of both halves fire; unlit = neither.
- FR-11 Obi's Blaze star stays (adds to the meter at the start of every turn). Kindled Chain is removed with its fields
  (`chain_moonlight`, `chain_min_cards`); Desperation then requires Obi's Heart. `SaveFile.SAVE_VERSION` goes up.
- FR-12 Moonlight onboarding, once per save (one story flag, `moonlight_meter_revealed`, set when the reveal has finished): while it is unset the meter is hidden in every dungeon fight, the prologue included; once set it is visible in every fight. Standalone combat (the Combat Test, tests, sims) always shows it. The old story trigger `moonlight_gained` stays gone.
- FR-12a The first level-up offer of a run, while the flag is unset, is a fixed list from data (Dream Shield, Moonstruck Glance, Alarm Clock) with no Skip and no Reroll; the cards keep their moon cost in their text. An empty list (inactive cards filtered) falls back to the normal random offer. Later offers are normal.
- FR-12b The first dungeon fight outside the prologue whose deck holds a Moonlight card (a spend gate or Moon-phase) plays the reveal: the meter is hidden, the opening hand is dealt, input stays blocked, the meter grows upward from its bottom edge with a fade-in and a sparkle trail, the moon pops when the trail reaches it, then Obi says three lines (+1 per card incl. replays, only so much room (no number: a star can raise it), a Spend card pays from the glowing part, the end of the turn empties it) (story trigger `moonlight_revealed`) while the meter keeps a soft glow, then the player gets control. Quitting mid-reveal replays it. Under instant playback (tests) it is instant. Debug: "End game at the bakery" sets the flag, a Dungeon-tab button "Reset Moonlight onboarding" clears it. No save version bump, no migration.
- FR-12c The first time Moonlight is really locked in a dungeon fight outside the prologue (a paid Spend card or a paid Moon-phase link; an unpaid one does not count), once per save (`first_moonlight_spent_seen`), after that play's animations and after the sequence tip if both are due, the witch asks whether the slots she spent are locked and Obi says they come back once the sequence clears up (story trigger `moonlight_spent`). The debug reset clears this flag too.

### Cards

Mana cost, rarity, reward flag, name and art of every card stay as they are unless said here. Numbers are placeholders
the owner tunes after playing. A spender's cost follows the meter it sees in a clean chain from empty: 2nd card 2, 3rd
card 5, 4th card 9.

- FR-13 Starter deck: Moonlight Beam x2, Pillow Punch x3, Dreamcatcher x3, Daydreaming x2 (10 cards), all plain.
- FR-14 Plain cards (hexed version in brackets, only for the starter deck's cards; keyword flags stay). Since 2027-01-01
  (Trello #195) Moonlight Crystal, Night Watch, Midnight Snack, Deep Sleep and Beauty Sleep are inactive, replaced by the
  Recoil cards of PRD `card-archetypes`:

| id | kind | effect |
|---|---|---|
| moonlight_beam | attack | Deal 2 damage (hexed 3) |
| pillow_punch | attack | Deal 4 damage (hexed 6) |
| dreamcatcher | defense | Gain 3 block (hexed 5) |
| moon_protection | defense | Gain 2 block |
| moonlight_crystal | attack | Deal 1 damage. Gain 1 block |
| sweet_dream (token) | attack | Deal 2 damage |
| hush | defense | Gain 1 block. With 3+ cards in the sequence, gain 4 instead |
| night_watch | defense | Gain 1 block. With 5+ block, gain 4 instead |
| midnight_snack | defense | Gain 2 block. At half health or less, gain 5 instead |
| heart_shaped_cookie | defense | Gain 2 block. If an enemy is charmed, draw 1 card |
| puppy_eyes | utility | Same Charm as today. Otherwise, gain 2 block |
| moon_pool | attack | Deal 2 damage per other card in your hand |
| counting_breaths | defense | Moon-phase (1). Gain 2 block |
| spiritual_instinct | utility | Wildcard. Ethereal. Draw 1 card |
| firefly_jar | attack | Deal 2 damage to every enemy |
| daydreaming | utility | Draw 1 card (hexed 2) |
| lucid_glimpse | utility | Draw 2 cards |
| deep_sleep | defense | Gain 2 block, +1 per card in the sequence |
| shooting_star | attack | Deal 3 damage. If it defeats an enemy, draw 1 card |
| snow_angel | defense | Gain 2 block, +2 per hit you stopped last turn |
| broom_swat | attack | Deal 5 damage |
| story_time | defense | Gain 5 block. Draw 1 card |
| moonrise | utility | Your next card costs 2 less. Draw 1 card |
| channel | utility | The previous card in the sequence resolves once more (nothing when there is none) |

- FR-15 Redesigned spenders (prices and numbers since changed: a spender asks 1 / 3 / 6 by its card cost by default,
  and a card may be priced by hand, ADR
  `moonlight-locks-from-the-top-of-a-meter-of-6-and-spenders-cost-1-3-6-by-card-cost`; `data/cards` is the source):

| id | text |
|---|---|
| moonfall | Sweep. Spend 5: Deal 3 damage to every enemy per card in the sequence |
| rooster_call | Spend 5: Deal 5 damage per card in the sequence |
| rude_awakening | Spend 9: Deal 10 damage per card in the sequence |
| jealous_spark | Sweep. Deal 1 damage to every enemy. Spend 4: charmed enemies gain 1 Smitten per card in the sequence |
| dreamweaver | Spend 5: Draw 1 card per card in the sequence (max 4) |
| goodnight_kiss | Deal 3 damage. Spend 1: +3 damage after each time this card resolves this turn (owner change 2026-12-30, Trello #170) |

- FR-16 The other spenders keep their effects and ask: 2 alarm_clock, counting_sheep, lavender_tea, starlight_needle,
  moonstruck_glance; 4 comet_shower, dream_shield, pillow_flurry, rem, wake_up; 5 cuddle_up, pond_reflection, serenade;
  6 slumber_party; 7 beauty_sleep (inactive now), pillow_avalanche; 8 masquerade; 9 eclipse, full_moon.
  Counting Sheep since 2026-12-30 (Trello #169): draw 1, Spend 1: draw 1 more.
- FR-17 At least a third of the reward pool are spenders.

### Colours

> Amended 2026-12-30 (ADR `dreams-cards-are-white-spell-pages-and-a-symbol-names-the-kind`): on Dreams cards the kinds below are told by a
> symbol instead of a colour, and a clause the meter can pay is bold with a filled moon, one it cannot plain with an outline
> moon (FR-22); in the sequence column a
> spender's own crescent is the icon of FR-21, a pale outline instead of a dimmed entry. Card text may go down to 20 px (FR-25).

- FR-18 A card's colour comes from what it does, never set by hand (one node-free function, colours in
  `data/card_kind_palette.tres`): attack red, defense blue, spender yellow, link cards (Moon-phase, Wildcard, dynamic
  cost, Fits anywhere) pink, everything else (draw and utility) purple.
- FR-19 A card has one colour, or two solid halves side by side (hard edge, no gradient) only when it is a plain card that both hits and
  blocks (red and blue). A spender is fully yellow, whatever else it does (attack, defense, link: R.E.M. too). A link card that spends
  nothing is pink. The kind label and Obi's casts keep following `CardData.kind`.
  Amended 2026-12-24 (ADR card-colours-show-utility-halves-and-linkers-are-their-own-pink-kind): attack or defense with
  a utility effect is red + purple or blue + purple (red + blue wins over utility); a link card (kind Linker) is always
  pink, over spender too; there is no kind label on the face; a Linker casts by what it does.

### UI

- FR-20 A vertical meter next to the sequence column: as tall as the cap with a notch per unit and three zones bottom to top,
  free (the glowing yellow), empty (the dark track), locked (matte silver, flat, a small lock glyph: a lower ceiling). The big number is
  free Moonlight, beside it "/ N" (the cap minus locked), and a lock with the locked amount only when something is locked.
  It shows what the event playback says, never the live engine.
- FR-21 A spender in the sequence column shows one icon, lit or unlit. Plain cards show none. An unlit one looks dim.
- FR-22 A spender's text opens its clause with a moon glyph and the Moonlight it asks, like a mana symbol ("(moon)2: Draw
  2 cards"; no badge on the art). The clause and its moon light when FREE Moonlight covers it now (locked never counts).
- FR-23 While a card is held over the column (or hovered in the hand), the meter shows the play from the play preview on
  an engine clone: can pay = the slice it would lock hatched in silver under the ceiling, the yellow it pays in red, and "→ free / room" after the payment; cannot pay
  = a line at the height it needs and "needs N"; would break the sequence = the silver zone faded with a red edge and the lock reading "N → 0" (the locked room
  frees, the yellow stays), plus the card's own preview; a card
  that spends nothing = the ghost level after the play and "→ N". A Moon-phase link shows the same; a short link shows
  the break in the column hint. A held spender's own icon and clause show whether it would light. Cards already in the
  column never change.
- FR-24 Feedback: a small pulse per +1; a payment drops the yellow and brings the silver ceiling down with a dull clunk;
  a break draws the silver back up while the yellow stays, then the new card's +1 lands; the end of the turn drains the whole bar; a gain at a full meter shakes "/ N".
- FR-25 It all works in touch mode and at the readable text sizes (nothing under 22 px).

### Process

- FR-26 Slices: 1 engine (FR-1..FR-10), 2 cards, card text, glossary, removal of dead effects and the Card Lab (FR-7, FR-8, FR-13..FR-17), 3 colours
  and UI (FR-18..FR-25), 4 stars, story trigger and docs (FR-11, FR-12). `main` stays playable after each.
- FR-27 Bots and sims run on the new rules; no enemy is retuned and no sim decides a number: the owner balances by hand.

## Non-Goals

- Repeating spenders, an opt-out to skip paying, carrying the meter over between turns.
- Generator cards, new spenders beyond the conversion, final numbers, final meter art and sounds.

## Success Metrics

- The acceptance list of the SDD holds, the preview agrees with the real play, and `tests/run_tests.sh full` passes.

## Open Questions

- All numbers are placeholders; the owner tunes them by hand after playing.
