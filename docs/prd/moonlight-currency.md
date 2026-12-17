---
type: Product Requirements Document
title: Moonlight currency
description: 'Moonlight becomes a per-turn currency with no passive bonus: generators fill it, spenders (activate, empower, spend all) and Moon-phase links consume it; every card reworked, six new cards'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-16T15:36:44Z
status: deprecated
lifecycle: superseded
superseded_by: new-moonlight-meter
owner: []
decisions:
  - moonlight-is-a-per-turn-currency-spent-through-a-spend-gate
---

# Moonlight currency

## Status

Superseded by PRD `new-moonlight-meter` (Moonlight is a meter that fills by 1 per resolution, spenders pay once when
played, no card generates Moonlight; the generators, Spend all and the SPENT counter are gone). Shipped before that. Built on the test branch `slice-66-moonlight-currency`, played by the owner on its web preview, then merged.

## Problem

Moonlight (the witch's stacking status) adds +1 to every hit and every block gain, and every play replays the whole
sequence, so cheap generators multiply and the Moonlight payoffs (Moonfall, Goodnight Kiss) grew quadratically: a 3-mana
turn could deal 150+ damage. The owner wants Moonlight to be the foundation of the deck's engine instead: the puzzle of a
turn is to build a sequence whose early cards generate the Moonlight the later cards need to answer the encounter.

## Approach

Decided in a grilling with the owner (2026-12-16). Moonlight is a currency: generators make it, spenders consume it, it does
nothing by itself. The sequence is the engine: a card at position i of an N-card sequence resolves N - i + 1 times, so
generators want the front and spenders the back. Card numbers are placeholders the owner tunes by hand.

## Requirements

### Rules

- FR-1 Moonlight is gained and spent within the witch's turn and resets to 0 at the end of her turn (as today). No cap.
- FR-2 Moonlight has no passive effect: no bonus to damage, block or anything else. It only matters when spent.
- FR-3 A spender pays on every resolution it can afford (first play and every replay). If the pool is short, its spend
  part fizzles and only its base part (if any) happens. No card has a "once" limit; no spend-all has a cap.
- FR-4 Three spender shapes, all through one generic spend gate:
  - ACTIVATE: nothing happens unless paid ("Spend 2: Draw 2").
  - EMPOWER: a base effect always happens; paying adds more ("Deal 4. Spend 2: +4 damage"). The default for commons.
  - SPEND ALL: drains the whole pool for a per-point effect (Moonfall, Dreamweaver).
- FR-5 Costs follow role: generators mostly cost 0-1, spenders mostly 2-3; link cards (Wildcard, Moon-phase, R.E.M.'s
  dynamic cost) let chains go up and down.
- FR-6 Moon-phase is the paid link: after a Moon-phase card any card may follow, paying the card's own Moon-phase cost in
  Moonlight; it is charged only when Moon-phase is the only reason the next card links (a card that links anyway pays
  nothing).
- FR-7 Every enemy archetype has a Moonlight answer (swarms: spend into Sweep; shield charges: many hits or a shield strip;
  tanks: a big single-target spend; spike turns: spend for block / Shield; debuffs: a cleanse; bad draws: spend to draw).
  Specialising in one is weaker at another, by design.
- FR-8 Obi's stars Kindled Chain and Blaze stay Moonlight generators, unchanged. Enemies are unchanged.
- FR-9 No cap on sacrificing cards for mana (watch in playtest).

### Cards (numbers are placeholders)

Text is the wording on the card; keep it short (no text under 22 px; trim any card that overflows). "Spend N:" is the
spend clause. Costs are mana. C / U / R = common / uncommon / rare. Hexed: see FR-12.

| id | name | rar | cost | role | text |
|---|---|---|---|---|---|
| moonlight_beam | Moonlight Beam | C | 0 | generator (starter) | Deal 1 damage. Gain 1 Moonlight. |
| moon_protection | Moon Protection | C | 0 | generator (starter) | Gain 1 block. Gain 1 Moonlight. |
| pillow_punch | Pillow Punch | C | 1 | empower (starter) | Deal 4 damage. Spend 2: +4 damage. |
| dreamcatcher | Dreamcatcher | C | 1 | empower (starter) | Gain 3 block. Spend 2: +4 block. |
| moonlight_crystal | Moonlight Crystal | C | 0 | generator | Gain 2 Moonlight. |
| lullaby | Lullaby | C | 1 | slow generator | Gain 3 block. Add a Sweet Dream to your draw pile. |
| daydreaming | Daydreaming | C | 1 | generator | Draw 1 card. Gain 1 Moonlight. |
| firefly_jar | Firefly Jar (new) | C | 1 | generator, Sweep | Deal 1 damage to every enemy. Gain 1 Moonlight. |
| moonrise | Moonrise | C | 2 | generator | Gain 3 Moonlight. Your next card costs 2 less. |
| starlight_needle | Starlight Needle (new) | C | 1 | empower: shields | Deal 3 damage. Spend 2: first remove 2 shield charges. |
| lavender_tea | Lavender Tea (new) | C | 1 | empower: debuffs | Gain 4 block. Spend 2: +3 block, remove your debuffs. |
| counting_sheep | Counting Sheep (new) | C | 1 | activate: draw | Spend 2: Draw 2 cards. |
| comet_shower | Comet Shower | C | 2 | empower, Sweep: swarms | Deal 3 damage to every enemy. Spend 2: +3 damage. |
| pillow_flurry | Pillow Flurry | C | 2 | empower: shields | Deal 3 damage twice. Spend 2: hit once more. |
| dream_shield | Dream Shield | C | 2 | empower: spikes | Gain 5 block. Spend 2: +6 block. |
| waning_moon | Waning Moon | C | 2 | paid link, Sweep | Moon-phase (2). Apply 2 Weak to every enemy. |
| slumber_party | Slumber Party | C | 3 | empower: crowds | Deal 3 damage per living enemy. Spend 2: +3 per enemy. |
| deep_sleep | Deep Sleep | U | 1 | generator | Gain 2 block. Gain 1 Moonlight per card in the sequence (max 3). |
| moon_pool | Moon Pool (new) | U | 0 | generator | Gain 1 Moonlight per other card in your hand (max 3). |
| lucid_glimpse | Lucid Glimpse | U | 1 | generator | Draw 1 card. Gain 2 Moonlight. |
| dream_bridge | Dream Bridge (new) | U | 1 | paid link | Moon-phase (1). Gain 2 block. |
| channel | Channel | U | 1 | converter | Gain 1 Moonlight. Spend 2: gain 4 Moonlight. |
| wake_up | Wake up | U | 1 | empower: mana | Spend 2: Gain 1 mana. |
| goodnight_kiss | Goodnight Kiss | U | 1 | activate: tanks | Spend 2: Deal 8 damage, doubled if it already paid in this sequence (max 16). |
| rem | R.E.M. | U | dynamic | link, empower: shields | Deal 2 damage (position + 1) times, max 4 hits. Spend 2: hit again as many times. |
| cuddle_up | Cuddle Up | U | 2 | empower: spikes | Gain 1 Shield (max 3). Spend 2: +1 Shield. |
| moonfall | Moonfall | U | 2 | spend all, Sweep: swarms | Spend all: Deal 2 damage to every enemy per Moonlight spent. |
| dreamweaver | Dreamweaver | R | 2 | spend all: draw | Spend all: Draw 1 card per 2 Moonlight spent. |
| eclipse | Eclipse | R | 2 | activate: tanks | Spend 5: Halve the enemy's HP. |
| beauty_sleep | Beauty Sleep | R | 2 | empower: spikes | Gain 6 block. Spend 3: +14 block. (Fix the "BeautySleep" name; add its CSV row.) |
| spiritual_instinct | Spiritual Instinct | R | 0 | free link | Wildcard. Ethereal. Gain 1 Moonlight. |
| sweet_dream | Sweet Dream (token) | C | 0 | generator | Deal 1 damage. Gain 1 Moonlight. (unchanged) |

- FR-10 Starter deck: Moonlight Beam x2, Moon Protection x2, Pillow Punch x3, Dreamcatcher x3 (never rewards).
- FR-11 Prologue deck: plain copies with no Moonlight, `prologue_pillow_punch` "Pillow Punch" (Deal 4 damage) x5 and
  `prologue_dreamcatcher` "Dreamcatcher" (Gain 3 block) x3, carrying a new `hidden` card flag: hidden cards are left out
  of the Grimoire, the debug Cards tab, the Combat Test's card lists and the reward pool; the importer allows a hidden card
  to share a display name with a visible one.
- FR-12 Every common is hexable (17 twins in `data/cards/hexed/`, the 8 existing ones rewritten); uncommons and rares
  never. The hex: generators gain 1 more Moonlight (and Beam / Protection / Firefly also +1 to their base number); empower
  cards spend 1 less (Spend 2 -> Spend 1); activate cards get a plain bump (Counting Sheep draws 3); Lullaby +2 block;
  Waning Moon's Moon-phase cost 2 -> 1; Moonrise gains 4.
- FR-13 Reward pool (`in_reward_pool`): every card above except the four starter cards, the token and the prologue cards:
  13 common, 10 uncommon, 4 rare.
- FR-14 Spore stays an enemy-only card, untouched. Sweet Dream is unchanged.

### UI

- FR-15 A Moonlight counter (moon icon and number) next to the mana orb replaces the Moonlight status badge on the witch;
  it shows 0 when empty, pulses on gain and dims on spend. Obi's existing first-Moonlight story trigger still fires.
- FR-16 The spend clause ("Spend N:") of a card's text is moon blue and lit when the pool can pay it now, greyed when it
  cannot. The drag preview over the sequence keeps showing the real outcome (spends included).
- FR-17 Keyword glossary, card tooltips and live "Damage now" notes no longer mention a Moonlight bonus.

### Process

- FR-18 Cards are authored in `data/cards/dreams_cards.csv` and imported with the card importer; the CSV is first synced
  with hand-edited `.tres` values (Dreamcatcher block 3). New kinds of effect are new scripts in
  `features/combat/effects/`. Tests encoding the old Moonlight rules are rewritten in the same branch.
- FR-19 No balance sims and no enemy retuning: the owner tunes the placeholder numbers by hand after playing the preview.

## Non-Goals

- Carrying Moonlight across turns (may come later as a card, not a rule).
- Enemies that interact with Moonlight; new or retuned enemies.
- New familiar stars, or changes to Kindled Chain / Blaze numbers.
- Fancy Moonlight visuals (beams flowing between cards).
- Merging into `main` before the owner has playtested the preview.

## Success Metrics

- In the preview build, a typical turn is decided by ordering: which generators go first and which spender gets fed.
- No 3-mana line deals more than about twice the median turn's damage (no quadratic payoff left).
- Every enemy archetype is answerable by a deck that specialised for it, and weaker for a deck that did not.
- `tests/run_tests.sh full` passes, including `test_no_soft_lock` with the bots playing the new cards.

## Open Questions

- All numbers are placeholders; the owner tunes them by hand after playing.
