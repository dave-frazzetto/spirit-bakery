# Combat module

Node-free rules in `logic/`, effects in `effects/`, statuses in `statuses/`, content in `data/` (cards, enemies, enemy_actions, encounters, statuses, combat/combat_settings.tres).
Decisions: `docs/adr/combat-engine-*.md`, `docs/adr/combat-balance-*.md`. The scene (`scenes/`, `debug/`) only presents the engine and forwards input.

## Driving the engine

```gdscript
var engine: CombatEngine = CombatEngine.from_request(request)   # builds, shuffles, starts: turn 1, hand drawn
engine.play_card(hand_index)       # bool; pays cost, card -> discard, entry joins the sequence (extend or break), whole sequence replays
engine.sacrifice_card(hand_index)  # bool; card -> discard, mana += settings.sacrifice_mana (flat, any card), never enters the sequence
engine.end_turn()                  # lose unused mana, sequence clears, every living enemy acts once front to back, next player turn starts (mana refills to settings.mana_per_turn)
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
| `mana` (refilled to `CombatSettings.mana_per_turn` every player turn, unspent mana is lost), `turn`, `outcome` (`ONGOING/WON/LOST`), `phase` (`PLAYER_TURN/ENEMY_TURN/OVER`), `is_over()` | |
| `sequence.entries` | `SequenceEntry` (player cards of this turn only): `display_name()`, `rules_text()`, `cost`, `owner`, `times_resolved` |
| `has_playable_card()` | some hand card is payable with current mana + `sacrifice_mana` for each OTHER hand card (false = the turn ends by itself) |
| `can_play(i)`, `can_sacrifice(i)`, `legal_actions()` | `CombatAction` (`type` PLAY/SACRIFICE/END_TURN, `hand_index`); END_TURN is always present while the fight is ongoing; any hand card may be sacrificed on the player turn |
| `preview_play(card)` | `PlayPreview.EXTEND / BREAK / UNAFFORDABLE` for the drag-over highlight; a sacrifice always gives `settings.sacrifice_mana` |
| `preview_play_outcome(i)` | `PlayOutcomePreview` (null when hand card `i` cannot be played): the play plus the whole replay run on a `clone()` (auto end off, no enemy turn; the real engine, its events and RNG are untouched). `enemies` (`EnemyOutcome` per living enemy, front to back: `enemy` = real `Combatant`, `health_lost`, `block_lost`, `block_gained`, `health_after`, `block_after`, `dies`, `total_damage()`), `outcome_for(enemy)`, `kills()`, witch `witch_block_gained`, `witch_healed`, `witch_health_lost`, `witch_block_lost`, `witch_sugar_gained/spent`, `witch_health_after`, `witch_block_after`, `fight_won`, `fight_lost`, `extends_sequence`, `card`, `hand_index` |
| `preview_combinations(card)`, `sequence.would_extend(card)` | `SequenceTracker.Combination` list (ASCENDING, DESCENDING, SAME_COST, SAME_KIND) linking the card to the last player entry, and the verdict |
| `get_intent(enemy)`, `intent_damage(enemy)` | next `EnemyActionData` of that enemy and the damage it would deal now |
| `make_result()` | `CombatResult` (won, health, turns) |
| `clone()` | independent copy for look-ahead |

## Event log (`CombatEvent`, field `type`)

A sacrifice produces `CARD_SACRIFICED` (`amount` = `sacrifice_mana`) and `MANA_CHANGED`. One play produces, in order: `CARD_PLAYED`, `MANA_CHANGED`, optional `SEQUENCE_BROKEN` (`entries_removed`), `ENTRY_ADDED`, then for every entry of the replay an `ACTIVATION` (`entry`, `entry_index`, `source`, `replay` = false only the first time that entry ever resolves) followed by its effect events: `DAMAGE` (`target`, `amount` = health lost, `blocked`), `BLOCK_GAINED`, `HEAL`, `SUGAR_GAINED`/`SUGAR_SPENT`, `STATUS_APPLIED`, `CARDS_DRAWN` (`cards`), `PILE_RESHUFFLED`, `DRAW_CAPPED`, `EFFECT_FAILED`. Deaths: `ENEMY_DIED`; `FIGHT_ENDED` (`text` won/lost) is the last event of a fight. Turn structure: `PLAYER_TURN_STARTED` (`amount` = turn), `MANA_CHANGED` (`amount` = `mana_per_turn`, the pool refills), then `BLOCK_CLEARED`, `STATUS_TICKED/EXPIRED`, `CARDS_DRAWN`; End of turn: optional `TURN_AUTO_ENDED` (`text` = reason, the turn ended by itself), `MANA_LOST` (`amount` = unspent mana) and `MANA_CHANGED` 0 when mana was left, `SEQUENCE_CLEARED` (`entries_removed`), `ENEMY_TURN_STARTED`, then per enemy `BLOCK_CLEARED`, status ticks, `ACTIVATION` (`action`, `entry_index` -1: enemy actions are not in the sequence) and its effect events, `INTENT_CHANGED` (`target` enemy, `action` = new intent). Every effect event carries `source`, `entry`, `entry_index` and `replay` so the view can animate the right attacker on every replay beat.

## Rules decisions worth knowing

- Static mana pool (PRD `static-mana-pool`, ADR `static-mana-pool-flat-sacrifice-and-play-preview-on-a-clone`): mana is set to `CombatSettings.mana_per_turn` (3) at every player turn start and unspent mana is lost at the end of the turn. Cards have no sacrifice value: any card sacrificed gives `CombatSettings.sacrifice_mana` (1) and goes to the discard pile.
- Combinations (PRD `sequence-combinations`): a card extends when it links to the LAST player entry by cost a step up (`CombatSettings.max_cost_step`, 1), same cost, or same colour (`CardData.kind`). Descending (a step down) exists but is switched off (`allow_descending`). Combinations mix freely along a sequence. A sequence with no player entries accepts any card. Toggles: `CombatSettings.allow_*`; kind colours and names: `data/card_kind_palette.tres`.
- The new card resolves once, as the last step of the replay (not twice). A card moves to the discard pile when played, before its effects.
- Turn-scoped sequence (ADR `turn-scoped-sequence-auto-end-turn-enemy-actions-outside`): the sequence clears at the end of every player turn; enemy actions resolve once on their turn and never join or replay in it.
- Auto end turn: after each play/sacrifice and at turn start, when `has_playable_card()` is false the turn ends by itself (`TURN_AUTO_ENDED`). At turn start this happens at most once per player action (play, sacrifice or End Turn; loop guard). Switch: `CombatSettings.auto_end_turn`.
- `OPPONENT_SECOND` with one enemy left hits the front enemy; `OPPONENT_BACK` hits whoever is last; `OPPONENT_BEHIND_FRONT` hits everyone but the front enemy (nobody when one is left). Multi-target Sugar spend happens once and the bonus applies to every target.
- Block clears at the start of its owner's turn; status counters tick at the start of the owner's turn and the status wears off at 0. Re-applying a status refreshes its duration.
- Effect draws are capped per player turn by `max_effect_draws_per_turn`.

## Adding content

Card, enemy, action and encounter are `.tres` files. A new effect kind is one script in `effects/` (`class_name XxxEffect extends CardEffect`, `apply(ctx: Object)` casts to `EffectContext`), a new status one script in `statuses/` extending `StatusEffect`.

## Tests and balance

`tests/unit/test_combat_*.gd` (rules, effects, turns, data, balance), `tests/support/combat_test_kit.gd` builds tiny in-memory fights. Balance sims (headless): `godot --headless --path . -s tests/support/run_combat_sim.gd -- <fight|run|cards> <strong|greedy|random> <n> [seed_offset]`. Bots in `logic/combat_bot.gd`: STRONG (`logic/combat_planner.gd`: per-turn search over play/sacrifice sequences on `clone()`s, scores the state after the enemies acted, plays fair with an unknown draw order), GREEDY, RANDOM. `tests/support/combat_run_sim.gd` plays a whole 3-fight run (carried health, rewards, campfire). Numbers and tables: `docs/adr/combat-and-run-balance-*.md`.

## The scene (`scenes/`, `debug/`)

`combat_scene.tscn` builds itself from a `CombatRequest` (no payload: starter deck vs `abyss_trio`; empty deck or no encounter fall back to those). Layout per SDD 7.8: sequence column far left (drop zone), witch + Obi and the enemies (intent over each, health bar, block, statuses, Sugar on the witch) centre, hand at the bottom, draw pile bottom-left, End Turn, the mana pool (`scenes/mana_pool.tscn`, `ManaPool`: one orb per mana and "current / per turn", values from the playback) and the discard pile bottom-right. When the turn ends by itself a "TURN OVER" notice shows over the battlefield and End Turn pulses (`turn_notice_beats`); enemy moves show their name over the enemy. Drag a hand card onto the mana pool to sacrifice it (the orbs it would add show in green) or onto the sequence column (EXTEND / BREAK / UNAFFORDABLE hint); the ghost card fades over a zone so its preview stays readable. While a playable card hovers the sequence column the scene calls `preview_play_outcome` and every `CombatantView` shows an `OutcomeBadge` (`scenes/outcome_badge.tscn`, icons drawn by `CombatIcon`, colours exported): damage ("-7", health plus block) and a skull "DIES" with a red body tint on enemies, block and heal gained (and self-damage) on the witch; the sequence hint adds "WINS THE FIGHT". The preview clears when the drag leaves the zone, drops or is cancelled. It runs only while the player can act, so the live engine equals the shown state. Hovering a hand card (no drag, player can act) shows the same preview as dragging it over the sequence column (column hint, outcome badges) plus a STARTS / EXTENDS / BREAKS / UNAFFORDABLE tag above the card, and a skull button at its bottom right; a right click on the card or a click on the skull sacrifices it (same `sacrifice_hand_card` path as the mana-pool drop; a right click during a drag only cancels the drag). Obi carries its own `SequenceJuice` with the column's tiers (around Obi's body, or in overlay mode a `overlay_obi_juice_size` box on the stage's FAMILIAR anchor). ADR `combat-hand-hover-preview-hand-sacrifice-and-obi-juice`. Double click plays; click a pile to see its cards. Playback of the event log is described in `docs/adr/combat-scene-*.md`; the Speed button cycles x1, x2, x4, instant. The result returns through `SceneRouter.return_to_caller({KEY_COMBAT_RESULT: result}, &"main_menu")` after a Victory/Defeat banner (click skips the wait).

Test API on the root (`CombatScene`): `play_hand_card(i)`, `sacrifice_hand_card(i)`, `end_turn()`, `begin_drag(i)` / `drag_to(p)` / `drop_at(p)`, `get_engine()`, `get_view_state()`, `get_outcome_preview()` (the `PlayOutcomePreview` shown, null when none), `get_mana_pool()` (`get_shown_mana()`, `get_count_text()`), `get_combatant_view(c).get_outcome_badge()` (`damage_shown`, `dies_shown`, `block_shown`, `heal_shown`), `hover_hand_card(i, hovered)`, `request_sacrifice_from_hand(i)`, `get_obi_juice()`, `is_animating()`, `wait_until_idle()`, `set_instant(b)`. Payload keys `combat_instant`, `combat_auto_return` (see `CombatScene.KEY_*`). `tests/support/combat_scene_driver.gd` plays whole fights through it.

### Overlay mode (Explorable Abyss)

With a `CombatStage` (`core/data_types/combat_stage.gd`) in the payload under `CombatScene.KEY_STAGE` (`combat_stage`) the scene is an overlay over the live dungeon room (the host gets it with `SceneRouter.instantiate(&"combat", payload)`, never loads the .tscn). Background, floor and the battlefield row are hidden; a soft shade (`HandShade`) sits behind the hand band only. Every combatant gets a badge-only `CombatantView` (`set_badge_only(true)`: intent, health bar, block, Sugar, statuses, popups, outcome preview; no body or name) under `BadgeLayer`, moved every frame so its bottom centre sits on `stage.get_screen_anchor(slot)` (`Vector2.INF` hides it). Slots are fixed at setup: witch `CombatStage.WITCH`, Obi `FAMILIAR`, enemies their index in `engine.enemies` at the start (`get_stage_slot(c)`). Playback calls the stage: `ACTIVATION` -> `play_lunge(source, target, beat)` (target = the first `DAMAGE` of that source before the next activation, else the front enemy for the witch and the witch for an enemy), `DAMAGE` -> `play_hit(target, beat)`, `ENEMY_DIED` -> `play_death(slot, 2 beats)`; with instant playback the duration is 0 and the calls still happen. The card UI (sequence column, hand, draw pile, End Turn, mana pool / sacrifice box, discard) is unchanged. The overlay fades in (`overlay_fade_seconds`), shows a short Victory / Defeat banner (`overlay_banner_seconds`, lighter dim `overlay_banner_dim`), then emits `combat_finished(result)` once and never calls the router, whatever `combat_auto_return` says; `finish(won)` does the same. Without a stage the scene behaves exactly as before. Test: `tests/integration/test_combat_overlay.gd` (fake stage).

`debug/combat_test.tscn`: pick any encounter from `data/encounters/`, a deck (starter, all cards, any other `DeckData` in `data/decks/`), seed and health, start, and read the last result.

## Juice (`scenes/juice/`)

`CombatSfx` plays one sound per resolving ability (attack / block / utility by card kind or enemy intent, rising in pitch along the replay); sounds and volumes are `data/combat/combat_sfx.tres`, placeholder WAVs come from `tools/sfx/generate_combat_sfx.py`. `SequenceJuice` overlays the sequence column: glow from 2 cards, fire from 4, fireworks and shaking cards from 7 (thresholds and looks are exports on `sequence_juice.tscn`); its glow, fire and fireworks are the shared pieces in `core/ui/juice/` (also used by Pastry Time). ADR `combat-juice-ability-sfx-and-sequence-vfx-tiers`.
