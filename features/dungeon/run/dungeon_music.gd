class_name DungeonMusic
extends AudioStreamPlayer
## The music of a dungeon run: the exploration and the combat loop play together from the run's start, in one
## [AudioStreamSynchronized], and only their volumes change, so a fight can start at any moment and both stay in step.
## The host calls [method start], [method set_combat] and [method fade_out]; nothing plays before [method start] (the
## prologue never calls it). Tunables: [DungeonMusicSettings]. It keeps playing while the game menu pauses the tree.

const EXPLORATION: int = 0
const COMBAT: int = 1

@export var settings: DungeonMusicSettings

var _stems: AudioStreamSynchronized
## 0 = exploration, 1 = combat.
var _mix: float = 0.0
var _mix_target: float = 0.0
## 0 = silent, 1 = full.
var _level: float = 0.0
var _level_target: float = 0.0
var _started: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


## Starts both loops from the top on the exploration loop, fading in.
func start() -> void:
	if _started or settings == null or settings.exploration == null or settings.combat == null:
		return
	_started = true
	_stems = AudioStreamSynchronized.new()
	_stems.stream_count = 2
	_stems.set_sync_stream(EXPLORATION, settings.exploration)
	_stems.set_sync_stream(COMBAT, settings.combat)
	_mix_target = 0.0
	_mix = 0.0
	_level = 0.0
	_level_target = 1.0
	_apply()
	stream = _stems
	play()
	set_process(true)


## Crossfades to the combat loop (true) or back to the exploration loop (false). [param instant]: no fade.
func set_combat(on: bool, instant: bool = false) -> void:
	_mix_target = 1.0 if on else 0.0
	if instant:
		_mix = _mix_target
		_apply()


## Fades the whole music to silence and stops it. It does not come back in this run.
func fade_out() -> void:
	_level_target = 0.0


func is_combat() -> bool:
	return _mix_target >= 0.5


## 0 = the exploration loop alone, 1 = the combat loop alone (as currently mixed).
func get_mix() -> float:
	return _mix


func _process(delta: float) -> void:
	if not _started:
		return
	_mix = MusicMix.toward(_mix, _mix_target, delta,
			settings.to_combat_seconds if _mix_target > _mix else settings.to_exploration_seconds)
	_level = MusicMix.toward(_level, _level_target, delta,
			settings.fade_in_seconds if _level_target > _level else settings.fade_out_seconds)
	_apply()
	if _level <= 0.0 and _level_target <= 0.0:
		stop()
		set_process(false)


func _apply() -> void:
	if _stems == null:
		return
	var gains: Vector2 = MusicMix.gains(_mix)
	_stems.set_sync_stream_volume(EXPLORATION, MusicMix.to_db(gains.x) + settings.exploration_trim_db)
	_stems.set_sync_stream_volume(COMBAT, MusicMix.to_db(gains.y) + settings.combat_trim_db)
	volume_db = MusicMix.to_db(_level) + settings.volume_db
