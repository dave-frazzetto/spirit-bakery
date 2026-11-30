# Combat module

Node-free rules in `logic/`, effects in `effects/`, statuses in `statuses/`, content in `data/` (cards, enemies, enemy_actions, encounters, statuses, combat/combat_settings.tres).
Decisions: `docs/adr/combat-engine-*.md`, `docs/adr/combat-balance-*.md`. The scene (`scenes/`, `debug/`) only presents the engine and forwards input.

## Driving the engine

```gdscript
var engine: CombatEngine = CombatEngine.from_request(request)   # builds, shuffles, starts: turn 1, hand drawn
engine.play_card(hand_index)       # bool; pays cost, card -> discard, entry joins the sequence (extend or break), whole sequence replays
engine.sacrifice_card(hand_index)  # bool; card -> discard, mana += card.sacrifice_value, never enters the sequence
engine.end_turn()                  # lose unused mana, sequence clears, every living enemy acts once front to back, next player turn starts
# A play or sacrifice that leaves no playable card ends the turn by itself (CombatSettings.auto_end_turn):
# check engine.turn (or CombatBot.same_turn) before calling end_turn() yourself.
for event: CombatEvent in engine.take_events(): ...   # events since the last call (engine.event_log has all)
```

Everything resolves instantly. Call an action, then `take_events()` and play the batch back as animations (about 0.2 s per beat); the engine state is already final when you read it, so the view must show values from the events (or snapshot health in the event playback), not from the live state, while animating.

Queries (all safe to call any time):

| Member | Meaning |
| --- | --- |
| `witch`, `enemies` (living, front to back), `fallen` | `Combatant`: `display_name`, `health`, `max_health`, `block`, `statuses` (`StatusEffect` with `duration`, `display_name`, `describe()`), `sugar`, `enemy_data` |
| `hand`, `draw_pile`, `discard_pile` | `Array[CardData]` (draw pile order is hidden information: show it unordered) |
| `mana`, `turn`, `outcome` (`ONGOING/WON/LOST`), `phase` (`PLAYER_TURN/ENEMY_TURN/OVER`), `is_over()` | |
| `sequence.entries` | `SequenceEntry` (player cards of this turn only): `display_name()`, `rules_text()`, `cost`, `owner`, `times_resolved` |
| `has_playable_card()` | some hand card is payable with current mana + sacrificing the other hand cards (false = the turn ends by itself) |
| `can_play(i)`, `can_sacrifice(i)`, `legal_actions()` | `CombatAction` (`type` PLAY/SACRIFICE/END_TURN, `hand_index`); END_TURN is always present while the fight is ongoing |
| `preview_play(card)` | `PlayPreview.EXTEND / BREAK / UNAFFORDABLE` for the drag-over highlight; sacrifice highlight is `card.sacrifice_value` |
| `preview_combinations(card)`, `sequence.would_extend(card)` | `SequenceTracker.Combination` list (ASCENDING, DESCENDING, SAME_COST, SAME_KIND) linking the card to the last player entry, and the verdict |
| `get_intent(enemy)`, `intent_damage(enemy)` | next `EnemyActionData` of that enemy and the damage it would deal now |
| `make_result()` | `CombatResult` (won, health, turns) |
| `clone()` | independent copy for look-ahead |

## Event log (`CombatEvent`, field `type`)

One play produces, in order: `CARD_PLAYED`, `MANA_CHANGED`, optional `SEQUENCE_BROKEN` (`entries_removed`), `ENTRY_ADDED`, then for every entry of the replay an `ACTIVATION` (`entry`, `entry_index`, `source`, `replay` = false only the first time that entry ever resolves) followed by its effect events: `DAMAGE` (`target`, `amount` = health lost, `blocked`), `BLOCK_GAINED`, `HEAL`, `SUGAR_GAINED`/`SUGAR_SPENT`, `STATUS_APPLIED`, `CARDS_DRAWN` (`cards`), `PILE_RESHUFFLED`, `DRAW_CAPPED`, `EFFECT_FAILED`. Deaths: `ENEMY_DIED`; `FIGHT_ENDED` (`text` won/lost) is the last event of a fight. Turn structure: `PLAYER_TURN_STARTED` (`amount` = turn), then `BLOCK_CLEARED`, `STATUS_TICKED/EXPIRED`, `CARDS_DRAWN`; End of turn: optional `TURN_AUTO_ENDED` (`text` = reason, the turn ended by itself), `MANA_LOST`, `SEQUENCE_CLEARED` (`entries_removed`), `ENEMY_TURN_STARTED`, then per enemy `BLOCK_CLEARED`, status ticks, `ACTIVATION` (`action`, `entry_index` -1: enemy actions are not in the sequence) and its effect events, `INTENT_CHANGED` (`target` enemy, `action` = new intent). Every effect event carries `source`, `entry`, `entry_index` and `replay` so the view can animate the right attacker on every replay beat.

## Rules decisions worth knowing

- Combinations (PRD `sequence-combinations`): a card extends when it links to the LAST player entry by cost a step up (`CombatSettings.max_cost_step`, 1), same cost, or same colour (`CardData.kind`). Descending (a step down) exists but is switched off (`allow_descending`). Combinations mix freely along a sequence. A sequence with no player entries accepts any card. Toggles: `CombatSettings.allow_*`; kind colours and names: `data/card_kind_palette.tres`.
- The new card resolves once, as the last step of the replay (not twice). A card moves to the discard pile when played, before its effects.
- Turn-scoped sequence (ADR `turn-scoped-sequence-auto-end-turn-enemy-actions-outside`): the sequence clears at the end of every player turn; enemy actions resolve once on their turn and never join or replay in it.
- Auto end turn: after each play/sacrifice and at turn start, when `has_playable_card()` is false the turn ends by itself (`TURN_AUTO_ENDED`). At turn start this happens at most once per player action (play, sacrifice or End Turn; loop guard). Switch: `CombatSettings.auto_end_turn`.
- `OPPONENT_SECOND` with one enemy left hits the front enemy; `OPPONENT_BACK` hits whoever is last. Multi-target Sugar spend happens once and the bonus applies to every target.
- Block clears at the start of its owner's turn; status counters tick at the start of the owner's turn and the status wears off at 0. Re-applying a status refreshes its duration.
- Effect draws are capped per player turn by `max_effect_draws_per_turn`.

## Adding content

Card, enemy, action and encounter are `.tres` files. A new effect kind is one script in `effects/` (`class_name XxxEffect extends CardEffect`, `apply(ctx: Object)` casts to `EffectContext`), a new status one script in `statuses/` extending `StatusEffect`.

## Tests and balance

`tests/unit/test_combat_*.gd` (rules, effects, turns, data, balance), `tests/support/combat_test_kit.gd` builds tiny in-memory fights. Balance sims (headless): `godot --headless --path . -s tests/support/run_combat_sim.gd -- <fight|run|cards> <strong|greedy|random> <n> [seed_offset]`. Bots in `logic/combat_bot.gd`: STRONG (`logic/combat_planner.gd`: per-turn search over play/sacrifice sequences on `clone()`s, scores the state after the enemies acted, plays fair with an unknown draw order), GREEDY, RANDOM. `tests/support/combat_run_sim.gd` plays a whole 3-fight run (carried health, rewards, campfire). Numbers and tables: `docs/adr/combat-and-run-balance-*.md`.

## The scene (`scenes/`, `debug/`)

`combat_scene.tscn` builds itself from a `CombatRequest` (no payload: starter deck vs `abyss_trio`; empty deck or no encounter fall back to those). Layout per SDD 7.8: sequence column far left (drop zone), witch + Obi and the enemies (intent over each, health bar, block, statuses, Sugar on the witch) centre, hand at the bottom, draw pile and mana bottom-left, sacrifice box, discard pile and End Turn bottom-right. When the turn ends by itself a "TURN OVER" notice shows over the battlefield and End Turn pulses (`turn_notice_beats`); enemy moves show their name over the enemy. Drag a hand card onto the sacrifice box (mana preview) or the sequence column (EXTEND / BREAK / UNAFFORDABLE preview); double click plays; click a pile to see its cards. Playback of the event log is described in `docs/adr/combat-scene-*.md`; the Speed button cycles x1, x2, x4, instant. The result returns through `SceneRouter.return_to_caller({KEY_COMBAT_RESULT: result}, &"main_menu")` after a Victory/Defeat banner (click skips the wait).

Test API on the root (`CombatScene`): `play_hand_card(i)`, `sacrifice_hand_card(i)`, `end_turn()`, `begin_drag(i)` / `drag_to(p)` / `drop_at(p)`, `get_engine()`, `get_view_state()`, `is_animating()`, `wait_until_idle()`, `set_instant(b)`. Payload keys `combat_instant`, `combat_auto_return` (see `CombatScene.KEY_*`). `tests/support/combat_scene_driver.gd` plays whole fights through it.

`debug/combat_test.tscn`: pick any encounter from `data/encounters/`, a deck (starter, all cards, any `DeckData` in `data/decks/`), seed and health, start, and read the last result.

## Juice (`scenes/juice/`)

`CombatSfx` plays one sound per resolving ability (attack / block / utility by card kind or enemy intent, rising in pitch along the replay); sounds and volumes are `data/combat/combat_sfx.tres`, placeholder WAVs come from `tools/sfx/generate_combat_sfx.py`. `SequenceJuice` overlays the sequence column: glow from 2 cards, fire from 4, fireworks and shaking cards from 7 (thresholds and looks are exports on `sequence_juice.tscn`). ADR `combat-juice-ability-sfx-and-sequence-vfx-tiers`.
