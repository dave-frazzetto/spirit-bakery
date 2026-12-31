class_name DungeonMusic
extends AudioStreamPlayer
## The music of a dungeon run. The exploration and the combat loop play together from the run's start, in one
## [AudioStreamSynchronized], and only their volumes change, so a fight can start at any moment and both stay in step. The
## boss fight has its own track of any length on a second player (the child `Boss`), from its beginning.
## The host says what happens: [method start], [method follow_room] every frame, [method start_fight] or
## [method start_boss_fight], [method end_fight], [method fade_out]; nothing plays before [method start] (the prologue never
## calls it). How loud each is: [DungeonMusicLevels]. Tunables: [DungeonMusicSettings]. It keeps playing while the game
## menu pauses the tree.

const EXPLORATION: int = 0
const COMBAT: int = 1

@export var settings: DungeonMusicSettings

var _stems: AudioStreamSynchronized
var _levels: DungeonMusicLevels

@onready var _boss: AudioStreamPlayer = $Boss


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	if settings != null:
		_levels = DungeonMusicLevels.new(settings)


## Starts both loops from the top on the exploration loop, fading in (silent in a room whose boss is beaten).
func start() -> void:
	if _stems != null or settings == null or settings.exploration == null or settings.combat == null:
		return
	_stems = AudioStreamSynchronized.new()
	_stems.stream_count = 2
	_stems.set_sync_stream(EXPLORATION, settings.exploration)
	_stems.set_sync_stream(COMBAT, settings.combat)
	_levels.step(0.0)
	_apply()
	stream = _stems
	play()
	set_process(true)


## Where the witch is: [param way] along the boss's corridor (0 to 1, 0 in any other room), and whether this room's boss is
## beaten. The exploration loop follows her down the corridor and back.
func follow_room(way: float, boss_beaten: bool) -> void:
	if _levels != null:
		_levels.way = way
		_levels.boss_beaten = boss_beaten


## Crossfades to the combat loop. [param instant]: no fade.
func start_fight(instant: bool = false) -> void:
	_set_fight(DungeonMusicLevels.Fight.COMMON, instant)


## THE call for the boss fight: the boss track from its beginning. Whoever starts the fight may call it early (a summon):
## a second call while the track is on changes nothing. Without a boss track the combat loop plays.
func start_boss_fight(instant: bool = false) -> void:
	if settings == null or settings.boss == null:
		start_fight(instant)
		return
	if is_boss_fight() or _stems == null:
		return
	_boss.stream = settings.boss
	_set_fight(DungeonMusicLevels.Fight.BOSS, instant)
	_boss.play()


## The fight was won: back to the exploration loop, or after the boss to silence ([method follow_room]).
func end_fight() -> void:
	_set_fight(DungeonMusicLevels.Fight.NONE, false)


## Fades everything to silence (a lost fight). It does not come back in this run.
func fade_out() -> void:
	if _levels != null:
		_levels.lost = true


func is_boss_fight() -> bool:
	return _levels != null and _levels.fight == DungeonMusicLevels.Fight.BOSS


## The loudness of each part as it is now.
func get_levels() -> DungeonMusicLevels:
	return _levels


func _set_fight(fight: DungeonMusicLevels.Fight, instant: bool) -> void:
	if _levels == null:
		return
	_levels.fight = fight
	if instant:
		_levels.skip_fight_fade()
	_apply()


func _process(delta: float) -> void:
	_levels.step(delta)
	_apply()
	# Paused, not stopped: both loops go on in step should they be wanted again (the debug menu brings a boss back).
	stream_paused = not _levels.are_loops_on()
	if _boss.playing and _levels.boss_gain() <= 0.0 and not _levels.is_boss_wanted():
		_boss.stop()


func _apply() -> void:
	if _stems == null:
		return
	_stems.set_sync_stream_volume(EXPLORATION, MusicMix.to_db(_levels.exploration_gain()) + settings.exploration_trim_db)
	_stems.set_sync_stream_volume(COMBAT, MusicMix.to_db(_levels.combat_gain()) + settings.combat_trim_db)
	volume_db = settings.volume_db
	_boss.volume_db = MusicMix.to_db(_levels.boss_gain()) + settings.volume_db + settings.boss_trim_db
