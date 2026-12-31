class_name Combatant
extends RefCounted
## The witch or one enemy during a fight: health, block, statuses, attack bonus, dream phase. Node-free runtime state;
## the shared EnemyData resource is never mutated.

var display_name: String = ""
var is_witch: bool = false
## Source data for enemies (null for the witch).
var enemy_data: EnemyData
var max_health: int = 1
var health: int = 1
var block: int = 0
## Runtime copies of applied statuses (never the shared templates). All of them expire at the end of the owner's turn.
var statuses: Array[StatusEffect] = []
## Permanent flat damage added to every hit this combatant deals (the Swell trait; never expires, adds up).
var attack_bonus: int = 0
## Shield charges left (SDD 6 FR-32): each hit spends one and deals 0; they persist across turns.
var shield_charges: int = 0
## Made during the fight (a split, SDD 6 FR-32): not part of the encounter, so it gives no bones.
var spawned: bool = false
## 1, or 2 once the enemy reached [member EnemyData.phase_two_at] (it then uses its phase two actions).
var phase: int = 1
## Index of the NEXT action in the enemy's loop (the intent).
var action_index: int = 0
## Waiting for its phase two ([member EnemyData.phase_two_waits]): no intent; its next turn is only the change.
var stunned: bool = false
## The living enemy that appeared with this one's phase two ([member EnemyData.phase_two_partner]), null once it is dead.
var partner: Combatant = null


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
	c.shield_charges = data.shield_charges
	return c


## Starts this enemy [param offset] steps into its action loop (wrapping), so identical copies do not act in step.
func start_offset(offset: int) -> void:
	var loop: Array[EnemyActionData] = _action_loop()
	if not loop.is_empty():
		action_index = posmod(offset, loop.size())


func is_alive() -> bool:
	return health > 0


func missing_health() -> int:
	return max_health - health


## The action this enemy will perform on its next turn (its intent), or null (also while [member stunned]).
func next_action() -> EnemyActionData:
	if stunned:
		return null
	var loop: Array[EnemyActionData] = _action_loop()
	if loop.is_empty():
		return null
	return loop[action_index % loop.size()]


func advance_action() -> void:
	var loop: Array[EnemyActionData] = _action_loop()
	if not loop.is_empty():
		action_index = (action_index + 1) % loop.size()


## The actions it goes through now: without a [member partner] the ones that need one are left out.
func _action_loop() -> Array[EnemyActionData]:
	if enemy_data == null:
		return []
	if phase < 2 or enemy_data.phase_two_actions.is_empty():
		return enemy_data.actions
	if partner != null:
		return enemy_data.phase_two_actions
	return enemy_data.phase_two_actions.filter(func(a: EnemyActionData) -> bool: return a == null or not a.only_with_partner)


## The [member partner] is dead: its actions leave the loop. The next action stays the same one, or, when it was one of
## those, becomes the one after it.
func lose_partner() -> void:
	var before: Array[EnemyActionData] = _action_loop().slice(0, action_index)
	partner = null
	action_index = before.filter(func(a: EnemyActionData) -> bool: return a == null or not a.only_with_partner).size()
	var left: int = _action_loop().size()
	action_index = action_index % left if left > 0 else 0


## Health this enemy still brings into the fight with its phase two (its partner's), for the bots: reaching phase two is not a
## setback, that health was always part of the fight.
func pending_health() -> int:
	if enemy_data == null or phase >= 2 or enemy_data.phase_two_at <= 0.0 or enemy_data.phase_two_partner == null:
		return 0
	return enemy_data.phase_two_partner.max_health


## Whether phase two is due now (health at or below the threshold, not started yet and not already waited for).
func should_enter_phase_two() -> bool:
	return enemy_data != null and phase == 1 and not stunned and enemy_data.phase_two_at > 0.0 and is_alive() \
		and float(health) <= float(max_health) * enemy_data.phase_two_at


## Starts phase two: the action loop restarts on the phase two actions. Returns the statuses it removed.
func enter_phase_two() -> Array[StatusEffect]:
	phase = 2
	stunned = false
	action_index = 0
	var removed: Array[StatusEffect] = []
	if enemy_data.phase_two_cleanses:
		removed = statuses.duplicate()
		statuses.clear()
	return removed


func is_asleep() -> bool:
	return find_status_of(SleepStatus) != null


func is_tempted() -> bool:
	return find_status_of(TemptStatus) != null


## The first status that is an instance of [param script] (a status class such as [SleepStatus]), or null.
func find_status_of(script: Script) -> StatusEffect:
	for status: StatusEffect in statuses:
		if is_instance_of(status, script):
			return status
	return null


## Whether this combatant cannot get statuses with [param id] (its traits, for example Restless, or phase two).
func is_immune(id: StringName) -> bool:
	if enemy_data == null:
		return false
	return enemy_data.immune_to.has(id) or (phase >= 2 and enemy_data.phase_two_immune_to.has(id))


## Removes the status that is an instance of [param script]. Returns it, or null when there was none.
func remove_status_of(script: Script) -> StatusEffect:
	var found: StatusEffect = find_status_of(script)
	if found != null:
		statuses.erase(found)
	return found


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


## Adds [param stacks] stacks of a status from a template (a runtime copy). Re-applying the same id merges into the
## existing one (the stacks add up; see [method StatusEffect.merge]). Returns the status the combatant now has, or
## null when it is immune.
func add_status(template: StatusEffect, stacks: int = 1) -> StatusEffect:
	if is_immune(template.id):
		return null
	var copy: StatusEffect = template.duplicate() as StatusEffect
	copy.set_stacks(stacks)
	for existing: StatusEffect in statuses:
		if existing.id == template.id:
			existing.merge(copy)
			return existing
	statuses.append(copy)
	return copy


## The end of this combatant's turn: every status expires, except the ones that last until its next turn
## ([member StatusEffect.until_next_turn]); those go with [param at_turn_start]. Returns the removed statuses.
func expire_statuses(at_turn_start: bool = false) -> Array[StatusEffect]:
	var removed: Array[StatusEffect] = statuses.filter(func(s: StatusEffect) -> bool: return not s.persists and s.until_next_turn == at_turn_start)
	for status: StatusEffect in removed:
		statuses.erase(status)
	return removed


## A copy without its [member partner]: [method CombatEngine.clone] links the copies.
func clone() -> Combatant:
	var c := Combatant.new()
	c.display_name = display_name
	c.is_witch = is_witch
	c.enemy_data = enemy_data
	c.max_health = max_health
	c.health = health
	c.block = block
	c.attack_bonus = attack_bonus
	c.shield_charges = shield_charges
	c.spawned = spawned
	c.phase = phase
	c.action_index = action_index
	c.stunned = stunned
	for status: StatusEffect in statuses:
		c.statuses.append(status.duplicate() as StatusEffect)
	return c
