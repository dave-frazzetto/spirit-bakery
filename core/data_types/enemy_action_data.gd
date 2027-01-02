class_name EnemyActionData
extends Resource
## One step of an enemy's action loop. When the enemy acts it adds this action to
## the sequence as an enemy card (SDD 7.4).

## Intent categories, used for the placeholder intent icon.
enum Intent { ATTACK, DEFEND, BUFF, HEAL, DEBUFF, UNKNOWN }

## Name shown on the enemy card in the sequence and on the intent tooltip.
@export var display_name: String = "Action"
## Fallback icon kind when the action has no effects, and the sound it plays.
@export var intent: Intent = Intent.ATTACK
## Default target for effects whose own target is INHERIT.
@export var target_rule: Targeting.Rule = Targeting.Rule.OPPONENT_FRONT
## Effects from the shared effect library.
@export var effects: Array[CardEffect] = []
## Phase two only: this action is in the loop only while the enemy that appeared with phase two
## ([member EnemyData.phase_two_partner]) lives.
@export var only_with_partner: bool = false
## Optional explicit description (overrides the generated one).
@export_multiline var description: String = ""


func get_rules_text() -> String:
	if not description.is_empty():
		return description
	var parts: PackedStringArray = []
	for effect: CardEffect in effects:
		if effect == null:
			continue
		var text: String = effect.rules_text()
		if not text.is_empty():
			parts.append(text)
	return ". ".join(parts)


## This action for a stronger version of its monster ([EnemyVariantData]): a copy whose effects hit and block in percent
## of this one's. [member description] is copied as it is, so a monster with variants leaves it empty.
func strengthened(damage_percent: int, block_percent: int) -> EnemyActionData:
	var copy: EnemyActionData = duplicate() as EnemyActionData
	copy.effects = strengthened_effects(effects, damage_percent, block_percent)
	return copy


## A new list of [param list]'s effects, each [method CardEffect.strengthened]; empty entries stay.
static func strengthened_effects(list: Array[CardEffect], damage_percent: int, block_percent: int) -> Array[CardEffect]:
	var out: Array[CardEffect] = []
	for effect: CardEffect in list:
		out.append(effect.strengthened(damage_percent, block_percent) if effect != null else null)
	return out
