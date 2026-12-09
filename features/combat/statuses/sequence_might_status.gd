class_name SequenceMightStatus
extends StatusEffect
## The witch's sequence damage from lit familiar stars (PRD familiar-constellations): while the current sequence holds
## at least a tier's minimum of player cards, her damage on others is multiplied by that tier's multiplier. Only the
## highest applicable multiplier applies (tiers never stack). Given by [CombatEngine] at the start of a fight from
## [member CombatRequest.witch_passives]; the template (name, text, colour) is [member CombatSettings.sequence_might].
## Permanent: lasts the whole fight.

## Minimum sequence length (player cards) -> damage multiplier. Filled per fight from the witch's passives.
@export var tiers: Dictionary[int, float] = {}


func _init() -> void:
	permanent = true


func modify_sequence_damage(amount: int, sequence_cards: int) -> int:
	return roundi(float(amount) * WitchPassives.best_multiplier(tiers, sequence_cards))


func describe() -> String:
	var keys: Array[int] = []
	keys.assign(tiers.keys())
	keys.sort()
	var parts: PackedStringArray = []
	for min_length: int in keys:
		parts.append("%d+ cards: x%s" % [min_length, String.num(tiers[min_length], 2)])
	return "%s (%s)" % [display_name, ", ".join(parts)] if not parts.is_empty() else display_name
