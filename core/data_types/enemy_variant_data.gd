class_name EnemyVariantData
extends Resource
## A rarer version of a monster: a small file that points to its base and sets only what differs. Everything else
## (actions, traits, art, biomes) is always the base's, so a change to the base changes its variants too. Play uses
## [method resolved] (ADR a-rarer-monster-is-a-small-file-over-its-base-resolved-into-one-runtime-copy).

## The monster it is a version of.
@export var base: EnemyData
@export var display_name: String = ""
## Its own colour while there is no art of its own.
@export var placeholder_color: Color = Color(0.5, 0.3, 0.6)
## How much bigger it is drawn than its base (1.2 = 20% bigger). Where it stands and what it bumps into stay the same.
@export_range(0.5, 3.0, 0.05) var size: float = 1.2

@export_group("Strength, in percent of the base")
## 100 = the same as the base.
@export_range(10, 1000, 5) var health_percent: int = 130
## Every hit of its actions.
@export_range(10, 1000, 5) var damage_percent: int = 120
## Every gain of block of its actions.
@export_range(10, 1000, 5) var block_percent: int = 120
@export_group("")

@export_group("Drop")
## The ingredient it drops instead of the base's. Its rarity is the variant's rarity.
@export var drop_ingredient: IngredientData
## How many of it.
@export_range(1, 99) var drop_amount: int = 1
@export_group("")

var _resolved: EnemyData


## The monster that is fought. Always the same object: a fight tells copies of one monster by it. Null without a
## [member base]. The base and its files are never written to.
func resolved() -> EnemyData:
	if _resolved != null:
		return _resolved
	if base == null:
		push_error("EnemyVariantData %s has no base monster" % resource_path)
		return null
	var copy: EnemyData = base.duplicate() as EnemyData
	copy.display_name = display_name
	copy.placeholder_color = placeholder_color
	copy.sprite_scale = base.sprite_scale * size
	copy.max_health = CardEffect.scaled(base.max_health, health_percent)
	copy.drop_ingredient = drop_ingredient
	copy.drop_amount = drop_amount
	# The copy still shares its arrays with the base: new ones are assigned, none is changed.
	var done: Dictionary[EnemyActionData, EnemyActionData] = {}
	copy.actions = _strengthened(base.actions, done)
	copy.phase_two_actions = _strengthened(base.phase_two_actions, done)
	copy.on_death_effects = EnemyActionData.strengthened_effects(base.on_death_effects, damage_percent, block_percent)
	_resolved = copy
	return _resolved


## The loop [param actions] with stronger copies. An action used more than once ([param done]: old -> new) is one copy.
func _strengthened(actions: Array[EnemyActionData], done: Dictionary[EnemyActionData, EnemyActionData]) -> Array[EnemyActionData]:
	var out: Array[EnemyActionData] = []
	for action: EnemyActionData in actions:
		if action != null and not done.has(action):
			done[action] = action.strengthened(damage_percent, block_percent)
		out.append(done[action] if action != null else null)
	return out
