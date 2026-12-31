class_name DungeonMusicLevels
extends RefCounted
## The rules of the dungeon music's loudness, node-free: how loud the exploration loop, the combat loop and the boss
## track are, from what is going on ([member fight], [member boss_beaten], [member lost]) and from how far along the boss's
## corridor the witch is ([member way]). [DungeonMusic] calls [method step] each frame and plays the gains.

enum Fight { NONE, COMMON, BOSS }

var settings: DungeonMusicSettings
var fight: Fight = Fight.NONE
## The boss of this room is beaten: silence from here to the bakery, whatever else happens in the room.
var boss_beaten: bool = false
## The run's last fight was lost: everything fades out and stays silent.
var lost: bool = false
## How far along the boss's corridor the witch is ([method BossApproach.progress]); 0 in every other room.
var way: float = 0.0

## 0 = the exploration loop, 1 = the combat loop.
var _mix: float = 0.0
## Both loops together, 0 to 1.
var _loops: float = 0.0
## The share the corridor leaves of the exploration loop, 0 to 1.
var _approach: float = 1.0
var _boss: float = 0.0


func _init(p_settings: DungeonMusicSettings) -> void:
	settings = p_settings


## What the corridor leaves of the exploration loop at [param progress]: 1 at its start, 0 from [param silent_at] on.
static func approach_gain(progress: float, silent_at: float) -> float:
	return clampf(1.0 - progress / maxf(silent_at, 0.001), 0.0, 1.0)


func step(delta: float) -> void:
	var mix_target: float = 1.0 if fight == Fight.COMMON else 0.0
	_mix = MusicMix.toward(_mix, mix_target, delta,
			settings.to_combat_seconds if mix_target > _mix else settings.to_exploration_seconds)
	# Nothing to hear yet: she may stand anywhere, no fade from where she was not.
	_approach = MusicMix.toward(_approach, approach_gain(way, settings.silent_at), delta,
			settings.follow_seconds if _loops > 0.0 else 0.0)
	var loops_target: float = 1.0 if are_loops_wanted() else 0.0
	_loops = MusicMix.toward(_loops, loops_target, delta,
			settings.fade_in_seconds if loops_target > _loops else settings.fade_out_seconds)
	var boss_target: float = 1.0 if is_boss_wanted() else 0.0
	var boss_seconds: float = settings.boss_fade_in_seconds
	if boss_target < _boss:
		boss_seconds = settings.fade_out_seconds if lost else settings.boss_fade_out_seconds
	_boss = MusicMix.toward(_boss, boss_target, delta, boss_seconds)


## The running fight's music at full, without its fade (a run resumed inside a fight).
func skip_fight_fade() -> void:
	if fight == Fight.BOSS:
		_boss = 1.0
	_mix = 1.0 if fight == Fight.COMMON else 0.0


func are_loops_wanted() -> bool:
	return not lost and not boss_beaten and fight != Fight.BOSS


func is_boss_wanted() -> bool:
	return not lost and fight == Fight.BOSS


func exploration_gain() -> float:
	return MusicMix.gains(_mix).x * _approach * _loops


## The corridor leaves a fight alone: enemies may chase her into it.
func combat_gain() -> float:
	return MusicMix.gains(_mix).y * _loops


func boss_gain() -> float:
	return _boss


## False when neither loop can be heard whatever the mix (the corridor's silence does not count: she may walk back).
func are_loops_on() -> bool:
	return _loops > 0.0 or are_loops_wanted()
