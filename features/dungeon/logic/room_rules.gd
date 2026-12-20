class_name RoomRules
extends RefCounted
## The rules of one dungeon room, independent of nodes and visuals: which enemies
## are alive, which doors and the pentagram are open, the grace period and the
## fight lifecycle. The room world feeds it touches and shows the result.

## OPTIONAL: blocks a side corridor. GUARD: blocks an exit door. BOSS: guards the pentagram. MINIBOSS: the hard extra
## fight of a miniboss room, alone in its den (it blocks nothing; winning it pays a rare card pick).
enum Role { OPTIONAL, GUARD, BOSS, MINIBOSS }

var grace_seconds: float = 1.0

var _enemies: Dictionary[StringName, Dictionary] = {}
var _grace_left: float = 0.0
var _active_fight: StringName = &""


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


func get_living_count() -> int:
	var count: int = 0
	for id: StringName in _enemies:
		if _enemies[id]["alive"]:
			count += 1
	return count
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
		if is_alive(id):
			return id
	return &""


func begin_fight(id: StringName) -> void:
	_active_fight = id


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
