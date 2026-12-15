class_name StoryFacts
extends RefCounted
## What story beats may know and record, node-free: story flags (saved with the game) and a run-scoped set of
## once records (cleared when a dungeon run starts). This base keeps both in memory (unit tests);
## [GameStateStoryFacts] reads and writes the flags in [code]GameState[/code] (the game).

var _flags: Dictionary[StringName, bool] = {}
var _run_records: Dictionary[StringName, bool] = {}


## A story flag; never set = false.
func get_flag(flag: StringName) -> bool:
	return _flags.get(flag, false)


func set_flag(flag: StringName) -> void:
	_flags[flag] = true


## True when the run-scoped record [param key] was set since the run started.
func has_run_record(key: StringName) -> bool:
	return _run_records.has(key)


func add_run_record(key: StringName) -> void:
	_run_records[key] = true


## Forgets every run-scoped record (a new run started).
func clear_run_records() -> void:
	_run_records.clear()


## The run-scoped record keys, for the save (they are kept only inside a dungeon run).
func run_records() -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(_run_records.keys())
	return out


## Replaces the run-scoped records with [param keys] (a dungeon run resumed from a save).
func set_run_records(keys: Array[StringName]) -> void:
	_run_records.clear()
	for key: StringName in keys:
		_run_records[key] = true
