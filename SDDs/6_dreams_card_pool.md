# Spirit Bakery - Dreams Familiar Card Pool (SDD)

Version 2026-12-13. Source: the designer's SDD (Claude Doc https://claude.ai/artifact/JJ8eCGGS5iXqGHkcfKnicq,
2026-12-12), with every open point settled in a design grilling session on 2026-12-13. Where the two differ, this
document wins.

> **Superseded in part:** the Moonlight currency rework (PRD `moonlight-currency`, ADR `moonlight-is-a-per-turn-currency-spent-through-a-spend-gate`) replaces the Moonlight rules below (the passive +1 damage and block, the multiplier cards, the once-paid Moon-phase and spenders, FR-7 / FR-9..FR-12, FR-21) and the card list. History is kept as written; the PRD is the current spec.

## Purpose and scope

This document defines the first 17 unique cards of the Dreams familiar, the simple teaching familiar of Spirit Bakery,
plus the rules they need, so they can be built as data and tuned with the combat bots. Dreams is built around long
sequences: damage and block come from the chain, and the build-around resource is Moonlight.

- **Scope:** the Dreams starter deck, commons, uncommons and rares, one shared rare (Spiritual Instinct), the token
  Sweet Dream, the status rework they need, depth-based reward rarity, two combat UI fixes, enemy archetypes and an
  encounter ramp tuned by bots.
- **Existing cards:** every current card is removed (placeholders). Only the Spore card stays, as enemy-only content
  for the Brood Queen.
- **School:** every card here, Spiritual Instinct included, is school Dreams. The old schools (Lullaby, Sleepwalk,
  Lucid) are removed.
- **Numbers:** first-pass values, tuned by the bots once typical sequence length and Moonlight per turn are measured.
- **Out of scope:** the Nightmares familiar, Drowsy, Sleep and Charm (now Tempt) payoff cards, Echo content, taunt, save migration
  (start a New Game).

## Delivery: four slices

Each slice is merged before the next starts.

1. Cards, rules and reward rarity.
2. Combat UI: darker terrain, enemy intents as icons.
3. Enemy roster, archetypes and encounters.
4. Bot tuning to the 50% difficulty goal.

## Core rules at a glance

- **Mana and hand:** 3 mana per turn (unspent mana is lost). Hand of 3, discarded at end of turn, a fresh 3 drawn each
  turn. No per-turn draw limit.
- **Sequence:** a card links when it costs exactly 1 more than the previous card. Every play replays the whole
  sequence, so the first card of a chain of N resolves N times. A card that does not link breaks the sequence.
- **Statuses:** every status lasts until the end of its owner's turn (the current turn if gained during it, otherwise
  the owner's next turn). Re-applying adds stacks; the badge number is the stack count.
- **Moonlight:** a stacking self status. Each stack adds +1 to the base damage of every hit the witch deals to
  enemies and +1 to every block she gains (once per gain, before Frail; slice 61). Never boosts self-damage. Resets at the end of the witch's turn only (not on break, not on
  sacrifice). Read live at each hit.
- **Damage order:** (base + Moonlight), then the card's Moonlight multiplier if any, then Sequence Might (Obi's stars),
  then Weak, rounded once at the end (Weak rounds down).
- **Spenders:** pay a fixed amount of Moonlight once; the spent Moonlight is gone before the hit is computed.
- **Moon-phase:** the card after a Moon-phase card may be any cost. The Moon-phase card itself must link normally. On
  each resolution with a following card, its own effects land first, then it pays 2 Moonlight; if short, that link
  fizzles (nothing spent), the replay finishes, then the sequence breaks.
- **Ethereal:** resolves once (never on replays), counts as a link everywhere, and is exiled for the rest of the fight
  when the sequence breaks or clears. Sacrificed from hand it is discarded instead.
- **Replays:** every effect runs on every resolution, except Moonrise's discount (first resolution only).
- **Sacrifice:** any card for 1 mana, locked in dungeon fights until Obi's Heart is lit. Card text never mentions it.
- **Balance ruler:** 1 mana is worth about 4 damage, block is about half the damage of an equal-cost attack, and
  fights should feel fast and aggressive.

### Worked examples

- Moonlight Beam (0) -> Pillow Punch (1): Beam resolves twice (+2 Moonlight), Punch once for 4 + 2 = 6.
- Moonfall with 4 Moonlight: (1 + 4) x 4 = 20 to every enemy.
- Slumber Party with 2 Moonlight and 3 enemies: (8 + 2) x 3 = 30 in one hit, +1 mana.
- R.E.M. as the 3rd card after a 2-cost card: costs 3, hits 4 times for (4 + M) each.
- Weak 1 on an enemy hitting for 4: 3.6, rounded down to 3.

## Card pool

17 unique cards: 3 starters (8 copies in the starter deck), 6 commons, 4 uncommons, 4 rares (one shared), plus the
token Sweet Dream.

## Detailed requirements

### Slice 1: cards, rules, reward rarity

**Wipe**
- FR-1 Delete every card in `data/cards` except `spore.tres` (kept, enemy-only, for the Brood Queen's spore actions:
  in no deck and no reward pool). The engine features only old cards used stay dormant (code kept, no content):
  Sleep and Rude Awakening, Charm (now Tempt), Echo, Once / Afterimage timings, Wildcard.
- FR-2 `CardData.School` becomes `{NONE, DREAMS}`; every new card, Spiritual Instinct included, is DREAMS. The old
  schools are removed everywhere (rewards affinity, Grimoire, importer, sims). Reward school weighting stays in code
  with no effect.
- FR-3 (changed 2026-12-17: the `.tres` files are the only source, the CSV is gone, see ADR `card-lab-reads-and-writes-the-game-s-card-files-directly`) Cards are authored as `data/cards/dreams_cards.csv` and imported with the card importer (`import-cards`
  skill), never hand-written. The importer is extended with the new columns (ethereal, moon_phase + moon_phase_cost,
  fits_anywhere, dynamic cost (R.E.M.), token, school DREAMS) and new effect scripts are auto-discovered.

**Cards** (numbers are first-pass, tuned by bots)

| Card | Rarity | Cost | Target | Effect |
| --- | --- | --- | --- | --- |
| Moonlight Beam | Starter (common, not in reward pool) | 0 | enemy | Deal 1 damage. Gain 1 Moonlight. |
| Pillow Punch | Starter | 1 | enemy | Deal 4 damage. |
| Dreamcatcher | Starter | 1 | self | Gain 2 block. |
| Lullaby | Common | 1 | self | Gain 3 block. Shuffle a Sweet Dream into your draw pile. |
| Daydreaming | Common | 1 | self | Draw 1 card. Gain 1 Moonlight. |
| Moonrise | Common | 2 | self | Gain 2 Moonlight. The next card played costs 1 less (min 0). |
| Comet Shower | Common | 2 | Sweep | Deal 4 damage to every enemy. |
| Waning Moon | Common | 2 | enemy | Moon-phase (2). Inflict 1 Weak. |
| Slumber Party | Common | 3 | enemy | Deal 8 damage for each living enemy. Gain 1 mana. |
| Deep Sleep | Uncommon | 1 | self | Gain 2 block. Gain 1 Moonlight per card in the sequence. |
| R.E.M. | Uncommon | previous chain cost + 1 | enemy | Deal 4 damage (position + 1) times. |
| Channel | Uncommon | 3 | self | Double your Moonlight. |
| Moonfall | Uncommon | 3 | Sweep | Deal 1 damage to every enemy, multiplied by Moonlight. |
| Dreamweaver | Rare | 3 | self | Draw 1 card per 2 Moonlight. |
| Eclipse | Rare | 2 | enemy | Ethereal. Spend 3 Moonlight: halve the enemy's current HP. |
| Goodnight Kiss | Rare | 1 | enemy | Deal 2 damage, doubled each time it resolves this sequence, multiplied by Moonlight. |
| Spiritual Instinct | Rare (shared) | 0 | self | Ethereal. Fits anywhere. |
| Sweet Dream (token) | token | 0 | enemy | Ethereal. Deal 1 damage. Gain 1 Moonlight. |

- FR-4 Starter deck (`data/decks/starter.tres`): Moonlight Beam x2, Pillow Punch x3, Dreamcatcher x3. Prologue deck
  (`data/decks/intro.tres`): Pillow Punch x5, Dreamcatcher x3 (single cost, no chain, as today). Reward pool: the 14
  non-starter, non-token cards.
- FR-5 Sweet Dream lives in `data/cards/tokens/`, flagged as a token: hidden from the Grimoire, rewards, the shop, the
  debug Cards tab and the Combat Test deck picker.

**Hand and draw**
- FR-6 `hand_size` 3; the hand is discarded at end of turn and a fresh 3 drawn each turn (mana stays 3). The per-turn
  draw cap (`max_effect_draws_per_turn`) is removed; draws are bounded only by the piles.

**Statuses**
- FR-7 Every status lasts until the end of its owner's turn: the current turn if gained during it, otherwise the
  owner's next turn. Re-applying adds stacks; the badge number is the stack count (duration moves out of the badge;
  statuses without stacks show the icon only). Effect duration overrides are removed.
- FR-8 Swell becomes a permanent enemy attack bonus (a trait shown as a badge, not a status); Sequence Might stays a
  witch passive (not a status); Restless becomes an `immune_to` trait.

**Moonlight**
- FR-9 Moonlight is a stacking status on the witch shown as a badge under her. Each stack adds +1 to the base damage of
  every hit she deals to enemies (every hit, every Sweep target, every R.E.M. hit), never to self-damage; it also adds +1 to every
  block she gains (once per gain, then Frail; slice 61). Damage order: (base + Moonlight), then Moonlight multiplier cards, then Sequence Might, then Weak, rounded
  once at the end. It is read live at each hit (gains earlier in a replay boost later hits) and resets only at the end
  of the witch's turn (not on break, not on sacrifice).
- FR-10 Multiplier cards: Moonfall deals (1 + M) x M, Goodnight Kiss (b + M) x M where b = 2, 4, 8... doubling along
  its own resolutions within one sequence (resets when the sequence clears or breaks); 0 Moonlight deals 0. Slumber
  Party deals (8 + M) x living enemies as one hit; Comet Shower (4 + M) per enemy. Only R.E.M. is multi-hit.
- FR-11 Optional Moonlight cap in `CombatSettings` (0 = off, default off).
- FR-12 Spenders pay a fixed amount once; spent Moonlight is gone before the hit is computed.
- FR-13 Every damage card shows its live damage on the card in hand (current Moonlight, enemy count, position), with
  the formula in the tooltip.

**Replays**
- FR-14 Every effect runs on every resolution (replays included), except Moonrise's discount (first resolution only).
  Channel, Dreamweaver and Lullaby's token repeat on every replay (balance risk accepted; bots measure it).

**Sequence mechanics**
- FR-15 Moon-phase (card flag + `moon_phase_cost`, default 2): the card after it may be any cost; the Moon-phase card
  itself must link normally (forward-only). On each resolution that has a following card, its own effects (Weak) land
  first, then it pays its cost; if Moonlight is short, that link fizzles (nothing spent), the replay finishes, then
  the sequence breaks. Playing it with less Moonlight is legal; the drag preview warns of the break.
- FR-16 Ethereal (card flag): the card resolves once (never on replays), counts as a link everywhere (Deep Sleep,
  position, sequence length tiers, juice), and is exiled for the rest of the fight when the sequence breaks or clears;
  an exile counter sits by the discard pile with a fade-out animation. An Ethereal card sacrificed from hand is
  discarded, not exiled. Exile touches only the fight's copy of the deck.
- FR-17 Spiritual Instinct (fits_anywhere flag, one-way): links after any card and then counts as chain cost 0, so the
  next card must cost 1. Wildcard stays dormant.
- FR-18 R.E.M.: chain cost = previous entry's chain cost + 1 (fixed on entry; Spiritual Instinct counts as 0); always
  links; first card of a sequence costs 0 (was 1, Trello #194). Discounts lower mana paid only. Damage 4 per hit, hits = position in the
  sequence + 1 (position counts R.E.M. itself and every entry). In hand it shows its live cost; outside combat
  (Grimoire, rewards, shop) "X+1".
- FR-19 Moonrise discount: set once, does not stack, used by the next card play (even a 0-cost or breaking play),
  not by a sacrifice, lost at end of turn. One engine function gives a card's live cost; every check (playable,
  auto end turn, preview, bots, card view) uses it.

**Other card rules**
- FR-20 Weak: -10% damage per stack on direct hits only (not DoT, not block), floored at 0, applied last, rounded down.
- FR-21 Eclipse with less than 3 Moonlight plays and links, the halving fizzles, nothing spent. Halving: the enemy
  keeps the ceiling, ignores block and shields, no Moonlight bonus, still runs death and phase-two checks; bosses
  halved in any phase; target falls back to the normal aim target.
- FR-22 Deep Sleep counts every entry in the sequence including itself, on every resolution, no cap.
- FR-23 Slumber Party counts living enemies at each resolution (target included), +1 mana every resolution.
- FR-24 Sacrifice stays locked until Obi's Heart; card text does not mention sacrifice.

**Rewards**
- FR-25 One rarity curve by depth (`MapNodeData.level`, 1 = first node) for every fight and the bone shop (at its own
  level, prices unchanged); the guard / optional distinction leaves rewards. Per slot, rolled independently:
  uncommon chance = `uncommon_per_level` x (level - 1) capped at `uncommon_cap`; rare = `rare_per_level` x (level - 2)
  capped at `rare_cap`; common takes the rest. First pass: 0.12 / 0.5 / 0.06 / 0.3 in `reward_pool.tres`. Empty rarity
  falls back to the next lower; no duplicates within one offer.

**Text, story, bots**
- FR-26 Glossary (`data/ui/keyword_glossary.tres`): add Moonlight, Ethereal, Moon-phase, Weak, Fits anywhere; remove
  entries of dormant mechanics no card shows, keep Spores. Sequence column "Next:" hints: after Moon-phase "any card
  (2 Moonlight)", after Spiritual Instinct "cost 1", after R.E.M. its chain cost + 1. Touch: long press as for any
  hover.
- FR-27 Story: reword `obi_first_sequence` for the ascending-cost rule and the Strange Creature "tarot cards" line;
  add one once-per-save Obi tip the first time Moonlight is gained (new StoryTriggers trigger + StoryBeat).
- FR-28 Bots, planner, preview clone and planner state key know Moonlight, discount, exile, chain cost and statuses.
  Sims drop card-name tables (`REWARD_RANK`, school focus).

### Slice 2: combat UI
- FR-29 Darken `GroundPatch`'s default tint (rooms with their own tint keep it) and give the badges under characters
  an outline / dark plate (exports on the combatant view). Check desktop and touch screenshots.
- FR-30 Enemy intents as icons: one icon per effect of the next action, no limit, each with its final number (after
  enemy buffs and the witch's Weak / Frail, before block; block, heal, poison stacks, shield charges too). Art from an
  `IntentIconSet` resource (kind -> texture) with the current placeholder shapes as fallback. Desktop: hovering the icon
  or the enemy shows "Next turn: <name>: <text>", ignored while dragging. Touch: long press always; tap on the icon when
  no hand card is selected. Traits (on-death, shield charges, Swell) and statuses use the same widget and tooltip.
- FR-35 Peeking hand: at rest the hand cards sit low on the bottom edge, only their top band on screen (cost and name,
  `CombatScene.hand_peek_fraction`, 0.5 of the card height); the hand row and the overlay's hand shade shrink to that
  band. Desktop: hovering a card raises it fully and grows it from its bottom edge (`hand_raised_scale` 1.35) over its
  neighbours with a short tween (`hand_raise_seconds`); a click (released in place) keeps it raised until the next click
  elsewhere; dragging works from the resting and the raised card as before (releasing over the raised card never
  plays). Touch: a tap raises and grows the card (the touch settings' `selected_card_scale`) and selects it as before
  (a following tap on an enemy, the sequence or the mana pool plays it); another card switches, empty space lowers it;
  long press tooltips and the inspector unchanged. Standalone and overlay alike.

### Slice 3: roster and encounters
- FR-31 Replace all enemies, actions and encounters with 6-8 archetype enemies (Dies with a bang, Shielded, Debuffer,
  Damage over time, Support, Glass cannon, Tank, Crowd, Scaler; hybrids Tank/Scaler, Support/Shielded, Debuffer/DoT).
  Keep ids for the abyss-edge fight (Strange Creature), the boss (Brood Queen, keeps spores and phase two at 50%) and
  the prologue ambush. Every action loop (phase two too) has 2-3 actions with at least one direct damage or DoT.
- FR-32 New enemy mechanics: on-death effects (after death, also on Eclipse / sweep kills, trait icon, splits up to 4
  alive, spawns give no bones); Shielded charges (each hit spends one and deals 0, a Sweep is one hit per enemy,
  charges persist, halving ignores them); Poison (status; deals its stacks once at the end of the witch's turn, then
  expires; the DoT enemy re-applies it); Weak and Frail (-10% block per stack, rounded down) from one percent status
  script; Tank gives block to allies (no taunt); Crowd uses low numbers only.
- FR-33 Encounters stay hand-placed per map node in `abyss_map.tscn`, ramped by node level (early 1-2 enemies testing
  damage and protection, later 3-4 mixed with kill-order puzzles; optional fights on their node's tier). Tests check
  invariants only. Combat Test and sims default to the first ramp fight.

### Slice 4: tuning
- FR-34 Greedy bot, 200 full runs with the starter deck, Obi's Heart lit and nothing else, campfire perks used,
  reward pick = rarest offered (ties random) with random picks reported alongside. Target: median share of combat
  nodes cleared along the route about 50%. Only enemy HP and action numbers change.


## Enemy archetypes (slice 3 reference)

| Archetype | What it does | Puzzle for the player |
| --- | --- | --- |
| Dies with a bang | Triggers an effect when it dies (damage you, buff others, split), shown in advance | Kill order; sweeps and big chains can set it off at a bad time |
| Shielded | Each hit spends a charge and deals 0, whatever its size | Many small hits beat one big hit: rewards Moonlight Beam replays and R.E.M., punishes Goodnight Kiss |
| Debuffer | Applies Weak (-10% damage per stack) or Frail (-10% block per stack) to the witch | How to absorb or avoid the debuff |
| Damage over time | Applies Poison: deals its stacks at the end of the witch's turn | Pushes the player to end the fight fast |
| Support | Heals or buffs the other enemies | Focus it first |
| Glass cannon | Low HP and a hard hit | Kill it before it hits: rewards Goodnight Kiss and Eclipse |
| Tank | Very high HP, weak attack, gives block to allies | A damage check: rewards multiplied hits and Eclipse |
| Crowd | Weak alone, groups of 3-4 | Sweeps (Comet Shower, Moonfall) and Slumber Party shine |
| Scaler | Gains a permanent attack bonus every round (Swell) | A clock: kill it early |

**Action rule:** every enemy loop (boss phase two included) has 2-3 rotating actions, at least one of them direct
damage or Poison. Design check for every enemy: could it, alone, ever stall the fight? If yes, give it an attack.

## Balance notes and bot checks

The main balance risk is Moonlight scaling: Channel doubling on every replay, Deep Sleep, Moonfall and Goodnight Kiss
are quadratic or exponential. Levers: card base numbers and the optional Moonlight cap (off by default).

Bot checks before tuning:
- Average sequence length and Moonlight generated per turn (are Moon-phase, Channel and Moonfall reachable?).
- Slumber Party damage by enemy count (strong at 3-4, weak at 1).
- R.E.M. hit counts by position against the 4-damage-per-mana ruler.
- Whether Channel, Deep Sleep, Dreamweaver and Moonfall together allow a one-turn win.
- Draw totals with no draw cap (Dreamweaver and Daydreaming on replays).

## Decision log (grilling session 2026-12-13)

| # | Decision |
| --- | --- |
| 1 | Four slices in order: cards + rules + rarity, combat UI, roster + encounters, tuning |
| 2 | Hand 3, discarded at end of turn, fresh 3 each turn |
| 3 | Old engine features stay dormant; only cards and old schools are deleted; Spore card kept for the boss |
| 4 | Spiritual Instinct: fits after any card, counts as cost 0 (next card costs 1) |
| 5 | School enum {NONE, DREAMS}; starters Common, not in the reward pool |
| 6 | Moonlight +M per hit and target, before Sequence Might and Weak, enemies only |
| 7 | Moonlight adds to base damage; multiplier cards are (base + M) x M; Moonfall base 1, Kiss base 2; optional cap; live damage on cards, formula in tooltip; only R.E.M. multi-hits |
| 8 | Moonlight read live, reset at end of turn only, shown as a status badge under the witch |
| 9-11 | Every status lasts 1 turn (until end of owner's turn), badge = stacks; Swell, Sequence Might, Restless become traits / passives |
| 12 | Weak: -10% per stack, round down, direct hits only, applied last |
| 13 | Moon-phase pays only with a follower, effects first, fizzle then break, forward-only, cost setting default 2 |
| 14 | Ethereal card flag; exiled on break or clear; sacrificed from hand = discarded |
| 15 | Moonrise discount once, no stacking, used by the next play, lost at end of turn |
| 16-17 | R.E.M. cost = previous chain cost + 1 (first card 0); hits = position + 1 |
| 18 | Every effect repeats on replays except Moonrise's discount |
| 19 | Goodnight Kiss doubles along its replays within one sequence |
| 20 | Lullaby token "Sweet Dream", shuffled into the draw pile, hidden token |
| 21 | Eclipse fizzles without spending; halving rounds up for the enemy; no per-turn draw limit |
| 22 | Slumber Party (8 + M) x living enemies, +1 mana every resolution |
| 23 | Sacrifice lock stays; bots test with Obi's Heart lit |
| 24 | Cards via an extended CSV importer |
| 25 | Prologue deck Pillow Punch x5 + Dreamcatcher x3; Obi lines reworded; one Moonlight tip |
| 26 | Glossary: new keywords, Spores kept, new "Next:" hints, long-press tooltips |
| 27 | One depth rarity curve for every fight and the shop |
| 28 | Greedy bot, 200 runs, Obi's Heart lit, rarest-card picks, median 50% of combat nodes, enemy numbers only |
| 29 | New roster of 6-8 archetype enemies; boss keeps spores and phase two |
| 30 | On-death (max 4 alive), hit shields, Poison 1-turn, Tank block only, Crowd low numbers |
| 31 | Debuffs: Weak and Frail, one percent status script |
| 32 | Encounters hand-placed per node, ramped by level |
| 33 | Darker default ground tint plus badge outline / plate |
| 34 | Intent icons per effect, no limit, final numbers, IntentIconSet art, hover / long press / tap tooltips |
| 35 | Slice 4: route sim on the real map (door-bound guards, campfire, optional fights off, Obi's Heart only); target median share 50% with mean 45-55% (4 combat nodes per route); tuned enemy HP and action numbers only: rarest median 50% / mean 51.5% (was 75% / 63.1%), random median 50% / mean 51.7%; fresh seeds 51.2%; boss kept at least as hard as the L5 guard (HP 95, Crush 11, Ravage 15); Stone Husk keeps its weak attack and ally block (Thump 3, Swell 1, block 5), HP 75 makes husk_lone a damage check |
| 36 | OPEN, owner decision: L5 (husk_wisp_beetle) and the boss win 0% for the greedy reference player, so no simulated first run finishes the dungeon and the 50% median sits on two walls (4 nodes per route: shares 25/50 or 50/75) rather than a gradual curve. Enemy-number-only fixes were probed (L5 at Husk HP 30, Pinch 4: 5-8%) and rejected as gutting the archetypes. Accept for now; revisit with stronger player tools or a stronger reference bot |
