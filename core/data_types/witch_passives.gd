class_name WitchPassives
extends RefCounted
## Permanent bonuses the witch brings into one fight (PRD familiar-constellations), filled by the dungeon from
## [FamiliarModifiers] into [member CombatRequest.witch_passives]. The prologue and the combat test leave it null.
## Node-free: the combat engine reads it at the start of the fight.

## Block the witch starts the fight with (after the first turn's block reset, so it covers the first enemy turn).
var start_block: int = 0
## Minimum sequence length (player cards) -> damage multiplier. Only the highest applicable multiplier applies.
var sequence_damage: Dictionary[int, float] = {}


## Whether nothing would change in the fight.
func is_empty() -> bool:
	return start_block <= 0 and sequence_damage.is_empty()


## The multiplier for a sequence of [param length] player cards: the highest one whose minimum length is reached,
## 1.0 when none is.
func sequence_multiplier(length: int) -> float:
	return best_multiplier(sequence_damage, length)


## The highest multiplier of [param tiers] (minimum length -> multiplier) whose minimum is at most [param length];
## 1.0 when none applies. Tiers never stack.
static func best_multiplier(tiers: Dictionary[int, float], length: int) -> float:
	var best: float = 1.0
	for min_length: int in tiers:
		if length >= min_length and tiers[min_length] > best:
			best = tiers[min_length]
	return best
