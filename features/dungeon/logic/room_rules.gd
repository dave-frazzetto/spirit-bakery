class_name RoomRules
extends RefCounted
## The rules of one dungeon room, independent of nodes and visuals: which enemies
## are alive, which doors and the pentagram are open, the grace period and the
## fight lifecycle. The room world feeds it touches and shows the result.

## OPTIONAL: blocks a side corridor. GUARD: blocks an exit door. BOSS: guards the pentagram, and may wait
## under it until he is summoned ([method hide_boss]). MINIBOSS: the hard extra
## fight of a miniboss room, alone in its den (it blocks nothing; winning it pays a rare card pick).
enum Role { OPTIONAL, GUARD, BOSS, MINIBOSS }

var grace_seconds: float = 1.0

var _enemies: Dictionary[StringName, Dictionary] = {}
var _grace_left: float = 0.0
var _active_fight: StringName = &""
## The boss who has not been summoned yet ("": none waits).
var _waiting_boss: StringName = &""


func _init(settings: DungeonSettings = null) -> void:
	if settings != null:
		grace_seconds = settings.grace_seconds


#region Enemies
## [param door_slot] is the exit door the GUARD blocks (-1 for optional enemies and the boss); [param also_blocks] are
## further doors the same guard keeps closed until it falls.
func add_enemy(id: StringName, role: Role, door_slot: int = -1, also_blocks: Array[int] = []) -> void:
	var slots: Array[int] = [door_slot]
	slots.append_array(also_blocks)
	_enemies[id] = {"role": role, "slots": slots, "alive": true}


func has_enemy(id: StringName) -> bool:
	return _enemies.has(id)


func is_alive(id: StringName) -> bool:
	return _enemies.has(id) and _enemies[id]["alive"]


func defeat(id: StringName) -> void:
	if _enemies.has(id):
		_enemies[id]["alive"] = false
	if id == _waiting_boss:
		_waiting_boss = &""


func get_living_count() -> int:
	var count: int = 0
	for id: StringName in _enemies:
		if _enemies[id]["alive"]:
			count += 1
	return count
#endregion


#region The summoned boss
## The boss [param id] is not there yet: nothing touches him and his fight cannot start until [method summon_boss]. He is
## alive all the same: the pentagram leads nowhere ([method is_pentagram_open]).
func hide_boss(id: StringName) -> void:
	if is_alive(id):
		_waiting_boss = id


func is_boss_waiting() -> bool:
	return _waiting_boss != &""


## The trap is sprung: the boss comes and his fight is on from here, so no other can start meanwhile. Returns his id
## ("": none waits, or a fight is running).
func summon_boss() -> StringName:
	if not is_boss_waiting() or is_fight_active():
		return &""
	var id: StringName = _waiting_boss
	begin_fight(id)
	return id
#endregion


#region Doors and pentagram
func is_door_open(slot: int) -> bool:
	for id: StringName in _enemies:
		var entry: Dictionary = _enemies[id]
		if entry["role"] == Role.GUARD and (entry["slots"] as Array[int]).has(slot) and entry["alive"]:
			return false
	return true


func is_pentagram_open() -> bool:
	for id: StringName in _enemies:
		var entry: Dictionary = _enemies[id]
		if entry["role"] == Role.BOSS and entry["alive"]:
			return false
	return true
#endregion


#region Grace
func start_grace() -> void:
	_grace_left = grace_seconds


func tick(delta: float) -> void:
	_grace_left = maxf(_grace_left - delta, 0.0)


func is_in_grace() -> bool:
	return _grace_left > 0.0
#endregion


#region Fights
## The enemy that starts a fight from this frame's touches: the FIRST touched id that is
## alive, or "" during grace or while a fight is already running.
func pick_encounter(touched: Array[StringName]) -> StringName:
	if is_in_grace() or is_fight_active():
		return &""
	for id: StringName in touched:
		if is_alive(id) and id != _waiting_boss:
			return id
	return &""


func begin_fight(id: StringName) -> void:
	_active_fight = id
	if id == _waiting_boss:
		# Summoned, or a saved run goes on in the middle of his fight.
		_waiting_boss = &""


func is_fight_active() -> bool:
	return _active_fight != &""


func get_active_fight() -> StringName:
	return _active_fight


## A won fight defeats its enemy. Any end restarts the grace period.
func end_fight(won: bool) -> void:
	if won and _active_fight != &"":
		defeat(_active_fight)
	_active_fight = &""
	start_grace()
#endregion
