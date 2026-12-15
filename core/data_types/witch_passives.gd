class_name WitchPassives
extends RefCounted
## Permanent bonuses the witch brings into one fight (PRD familiar-constellations), filled by the dungeon from
## [FamiliarModifiers] into [member CombatRequest.witch_passives] (the prologue gets empty passives: no bonus,
## sacrificing locked). The combat test leaves it null, which also leaves sacrificing unrestricted there. Node-free: the combat engine reads it at the start of the fight.

## Whether the witch may sacrifice hand cards for mana. False until a star that unlocks it is lit (Obi's Heart):
## every dungeon fight (prologue included) has passives, so sacrificing is gated there.
var sacrifice_unlocked: bool = false

## Block the witch starts the fight with (after the first turn's block reset, so it covers the first enemy turn).
var start_block: int = 0
## Minimum sequence length (player cards) -> damage multiplier. Only the highest applicable multiplier applies.
var sequence_damage: Dictionary[int, float] = {}
## Moonlight a play gains when it leaves [member chain_min_cards] or more player cards in the sequence (Kindled Chain).
var chain_moonlight: int = 0
var chain_min_cards: int = 3
## Extra damage percent while at or below [member low_health_percent] of max HP (Desperation).
var low_health_damage_percent: int = 0
var low_health_percent: int = 50
## Extra damage percent against an enemy with Block (Shellbreaker).
var block_breaker_percent: int = 0
## Uses of Obi's Paw this fight (armed by clicking Obi: the next card costs 0 mana).
var paw_uses: int = 0
## Moonlight at the start of every player turn (Blaze).
var turn_moonlight: int = 0
## Percent of max HP a lethal hit leaves her at, once (Second Wind); 0 = none or already used this run.
var second_wind_percent: int = 0


## Whether no bonus applies (sacrificing locked included).
func is_empty() -> bool:
	return not sacrifice_unlocked and start_block <= 0 and sequence_damage.is_empty() and chain_moonlight <= 0 \
			and low_health_damage_percent <= 0 and block_breaker_percent <= 0 and paw_uses <= 0 \
			and turn_moonlight <= 0 and second_wind_percent <= 0


## One line for the witch's trait badge, for example "Lantern's Might: 3+ cards x1.5, 5+ cards x2" ([param label]
## names the passive). Just the label when there is no sequence damage.
func describe(label: String) -> String:
	var keys: Array[int] = []
	keys.assign(sequence_damage.keys())
	keys.sort()
	var parts: PackedStringArray = []
	for min_length: int in keys:
		parts.append("%d+ cards x%s" % [min_length, String.num(sequence_damage[min_length], 2)])
	return "%s: %s" % [label, ", ".join(parts)] if not parts.is_empty() else label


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
