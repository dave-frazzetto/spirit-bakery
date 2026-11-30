class_name Combatant
extends RefCounted
## The witch or one enemy during a fight: health, block, statuses, Sugar. Node-free runtime state;
## the shared EnemyData resource is never mutated.

var display_name: String = ""
var is_witch: bool = false
## Source data for enemies (null for the witch).
var enemy_data: EnemyData
var max_health: int = 1
var health: int = 1
var block: int = 0
## Runtime copies of applied statuses (never the shared templates).
var statuses: Array[StatusEffect] = []
## Sugar counter (SDD 11.1). Only meaningful for the witch.
var sugar: int = 0
## Index of the NEXT action in the enemy's loop (the intent).
var action_index: int = 0


static func make_witch(hp: int, max_hp: int) -> Combatant:
	var c := Combatant.new()
	c.display_name = "Witch"
	c.is_witch = true
	c.max_health = max_hp
	c.health = clampi(hp, 0, max_hp)
	return c


static func make_enemy(data: EnemyData) -> Combatant:
	var c := Combatant.new()
	c.display_name = data.display_name
	c.enemy_data = data
	c.max_health = data.max_health
	c.health = data.max_health
	return c


func is_alive() -> bool:
	return health > 0


func missing_health() -> int:
	return max_health - health


## The action this enemy will perform on its next turn (its intent), or null.
func next_action() -> EnemyActionData:
	if enemy_data == null or enemy_data.actions.is_empty():
		return null
	return enemy_data.actions[action_index % enemy_data.actions.size()]


func advance_action() -> void:
	if enemy_data != null and not enemy_data.actions.is_empty():
		action_index = (action_index + 1) % enemy_data.actions.size()


func modify_outgoing(amount: int) -> int:
	for status: StatusEffect in statuses:
		amount = status.modify_outgoing_damage(amount)
	return maxi(0, amount)


func modify_incoming(amount: int) -> int:
	for status: StatusEffect in statuses:
		amount = status.modify_incoming_damage(amount)
	return maxi(0, amount)


## Applies block first, then health. Returns [health lost, blocked].
func take_damage(amount: int) -> Vector2i:
	var absorbed: int = mini(block, amount)
	block -= absorbed
	var lost: int = mini(health, amount - absorbed)
	health -= lost
	return Vector2i(lost, absorbed)


## Heals, never above max. Returns the health actually restored.
func heal(amount: int) -> int:
	var restored: int = clampi(amount, 0, max_health - health)
	health += restored
	return restored


## Adds a status from a template. Re-applying the same id refreshes the duration (no stacking).
func add_status(template: StatusEffect) -> StatusEffect:
	for existing: StatusEffect in statuses:
		if existing.id == template.id:
			existing.duration = maxi(existing.duration, template.duration)
			return existing
	var copy: StatusEffect = template.duplicate() as StatusEffect
	statuses.append(copy)
	return copy


func clone() -> Combatant:
	var c := Combatant.new()
	c.display_name = display_name
	c.is_witch = is_witch
	c.enemy_data = enemy_data
	c.max_health = max_health
	c.health = health
	c.block = block
	c.sugar = sugar
	c.action_index = action_index
	for status: StatusEffect in statuses:
		c.statuses.append(status.duplicate() as StatusEffect)
	return c
