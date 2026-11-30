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
## Hand is topped up to this many cards at the start of each player turn (never discards).
@export_range(1, 12) var hand_size: int = 5
## Safeguard against runaway replayed draw cards (SDD balance watch): effect draws allowed per player turn
## (start-of-turn refill does not count). 0 = unlimited.
@export_range(0, 99) var max_effect_draws_per_turn: int = 8
