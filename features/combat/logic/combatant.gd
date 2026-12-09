class_name Combatant
extends RefCounted
## The witch or one enemy during a fight: health, block, statuses, dream phase. Node-free runtime state;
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
## 1, or 2 once the enemy reached [member EnemyData.phase_two_at] (it then uses its phase two actions).
var phase: int = 1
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
	var loop: Array[EnemyActionData] = _action_loop()
	if loop.is_empty():
		return null
	return loop[action_index % loop.size()]


func advance_action() -> void:
	var loop: Array[EnemyActionData] = _action_loop()
	if not loop.is_empty():
		action_index = (action_index + 1) % loop.size()


func _action_loop() -> Array[EnemyActionData]:
	if enemy_data == null:
		return []
	if phase >= 2 and not enemy_data.phase_two_actions.is_empty():
		return enemy_data.phase_two_actions
	return enemy_data.actions


## Whether phase two should start now (health at or below the threshold, not started yet).
func should_enter_phase_two() -> bool:
	return enemy_data != null and phase == 1 and enemy_data.phase_two_at > 0.0 and is_alive() \
		and float(health) <= float(max_health) * enemy_data.phase_two_at


## Starts phase two: the action loop restarts on the phase two actions. Returns the statuses it removed.
func enter_phase_two() -> Array[StatusEffect]:
	phase = 2
	action_index = 0
	var removed: Array[StatusEffect] = []
	if enemy_data.phase_two_cleanses:
		removed = statuses.duplicate()
		statuses.clear()
	return removed


func is_asleep() -> bool:
	return find_status_of(SleepStatus) != null


func is_charmed() -> bool:
	return find_status_of(CharmStatus) != null


## The first status that is an instance of [param script] (a status class such as [SleepStatus]), or null.
func find_status_of(script: Script) -> StatusEffect:
	for status: StatusEffect in statuses:
		if is_instance_of(status, script):
			return status
	return null


## Whether this combatant cannot get statuses with [param id] (its traits, phase two, or an ImmunityStatus).
func is_immune(id: StringName) -> bool:
	if enemy_data != null:
		if enemy_data.immune_to.has(id):
			return true
		if phase >= 2 and enemy_data.phase_two_immune_to.has(id):
			return true
	for status: StatusEffect in statuses:
		var immunity: ImmunityStatus = status as ImmunityStatus
		if immunity != null and immunity.immune_to.has(id):
			return true
	return false


## Removes the status that is an instance of [param script]. Returns it, or null when there was none.
func remove_status_of(script: Script) -> StatusEffect:
	var found: StatusEffect = find_status_of(script)
	if found != null:
		statuses.erase(found)
	return found


## Outgoing damage through every status: flat modifiers first, then (when [param sequence_cards] > 0, the player
## cards of the current sequence) the sequence modifiers ([method StatusEffect.modify_sequence_damage]).
func modify_outgoing(amount: int, sequence_cards: int = 0) -> int:
	for status: StatusEffect in statuses:
		amount = status.modify_outgoing_damage(amount)
	if sequence_cards > 0:
		for status: StatusEffect in statuses:
			amount = status.modify_sequence_damage(amount, sequence_cards)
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


## Adds a status from a template (a runtime copy, [param duration] > 0 overrides the template's). Re-applying the
## same id merges into the existing one (refreshes the duration; see [method StatusEffect.merge]). Returns null when
## this combatant is immune to it.
func add_status(template: StatusEffect, duration: int = 0) -> StatusEffect:
	if is_immune(template.id):
		return null
	var copy: StatusEffect = template.duplicate() as StatusEffect
	if duration > 0:
		copy.duration = duration
	for existing: StatusEffect in statuses:
		if existing.id == template.id:
			existing.merge(copy)
			return existing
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
	c.phase = phase
	c.action_index = action_index
	for status: StatusEffect in statuses:
		c.statuses.append(status.duplicate() as StatusEffect)
	return c
