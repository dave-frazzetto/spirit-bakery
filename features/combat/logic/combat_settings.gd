class_name CombatSettings
extends Resource
## Designer-tunable combat rule settings (SDD 7.3 "one setting", 11.1). Edit `data/combat/combat_settings.tres`.

## When the sequence replays (SDD 7.3 / 7.4).
enum Timing {
	## Default. Only a PLAYER card added to the sequence replays the whole sequence. An ENEMY card
	## resolves once, immediately, and then replays whenever the player extends the sequence (SDD 7.4).
	PLAYER_ADDS_REPLAY,
	## Every card added, player or enemy, replays the whole sequence (the enemy's own card included).
	ALL_ADDS_REPLAY,
}

@export var timing: Timing = Timing.PLAYER_ADDS_REPLAY
@export_group("Sequence combinations")
## A card may cost up to [member max_cost_step] more than the previous one.
@export var allow_ascending: bool = true
## A card may cost up to [member max_cost_step] less than the previous one. Off in the current rules.
@export var allow_descending: bool = false
## A card may repeat the previous cost.
@export var allow_same_cost: bool = true
## A card may share the previous colour (card kind: attack, defense, utility).
@export var allow_same_kind: bool = true
## Largest cost difference that still counts as ascending or descending (1 = neighbouring costs only).
@export_range(1, 5) var max_cost_step: int = 1
@export_group("")
## Hand is topped up to this many cards at the start of each player turn (never discards).
@export_range(1, 12) var hand_size: int = 5
## Safeguard against runaway replayed draw cards (SDD balance watch): effect draws allowed per player turn
## (start-of-turn refill does not count). 0 = unlimited.
@export_range(0, 99) var max_effect_draws_per_turn: int = 8


## The combinations switched on above, as [enum SequenceTracker.Combination] values.
func allowed_combinations() -> Array[SequenceTracker.Combination]:
	var out: Array[SequenceTracker.Combination] = []
	if allow_ascending:
		out.append(SequenceTracker.Combination.ASCENDING)
	if allow_descending:
		out.append(SequenceTracker.Combination.DESCENDING)
	if allow_same_cost:
		out.append(SequenceTracker.Combination.SAME_COST)
	if allow_same_kind:
		out.append(SequenceTracker.Combination.SAME_KIND)
	return out
