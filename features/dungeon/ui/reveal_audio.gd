class_name RevealAudio
extends Node
## Plays the sounds of the level-up reveal ([LevelRevealSounds]): the ambient loop on the Music bus, everything else on
## SFX. Its players pause with the tree, so the pause menu silences the reveal and it goes on from there.

@export var sounds: LevelRevealSounds
@export var sfx_bus: StringName = &"SFX"
@export var music_bus: StringName = &"Music"
## Sounds that may overlap.
@export_range(1, 16) var voices: int = 6

const SILENT_DB := -60.0

var _ambient: AudioStreamPlayer
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _fade: Tween
## Seconds to the next chime; negative while no chimes ring.
var _chime_in: float = -1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_ambient = _new_player(music_bus)
	for i: int in voices:
		_players.append(_new_player(sfx_bus))


func _process(delta: float) -> void:
	if _chime_in < 0.0:
		return
	_chime_in -= delta
	if _chime_in < 0.0:
		_chime_in = _rng.randf_range(sounds.chime_every.x, sounds.chime_every.y)
		var pitch: float = sounds.chime_pitches.pick_random() if not sounds.chime_pitches.is_empty() else 0.0
		_play(sounds.chime, sounds.chime_db, pow(2.0, pitch / 12.0))


## The ball appears: the loop fades in (it keeps going if it already plays).
func start_ambient() -> void:
	if not _ambient.playing:
		# Streamed: the web build would otherwise convert the whole file, in one go, at the first play.
		_ambient.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		_ambient.stream = sounds.ambient
		_ambient.volume_db = SILENT_DB
		_ambient.play()
	_fade_ambient(sounds.ambient_db, sounds.ambient_fade_in)


func set_chimes(on: bool) -> void:
	_chime_in = 0.3 if on else -1.0


func play_shake(effect: LevelRevealPlan.Effect) -> void:
	_play(sounds.shake_rare if effect == LevelRevealPlan.Effect.RARE else sounds.shake_uncommon, sounds.card_db)


func play_flight() -> void:
	_play(sounds.rare_fly, sounds.card_db)


## The face of a card shows.
func play_face(effect: LevelRevealPlan.Effect) -> void:
	match effect:
		LevelRevealPlan.Effect.PLAIN:
			_play(sounds.flip_plain, sounds.card_db)
		LevelRevealPlan.Effect.COMMON:
			_play(sounds.flip_common, sounds.card_db)
		LevelRevealPlan.Effect.UNCOMMON:
			_play(sounds.flip_uncommon, sounds.card_db)
		LevelRevealPlan.Effect.RARE:
			_play(sounds.rare_boom, sounds.rare_boom_db)


## The screen closes: the loop fades out, sounds still ringing end by themselves.
func fade_out() -> void:
	set_chimes(false)
	_fade_ambient(SILENT_DB, sounds.ambient_fade_out)
	_fade.tween_callback(_ambient.stop)


## Silence at once.
func stop() -> void:
	set_chimes(false)
	if _fade != null:
		_fade.kill()
	_ambient.stop()
	for player: AudioStreamPlayer in _players:
		player.stop()


func is_ambient_playing() -> bool:
	return _ambient.playing


func _fade_ambient(to_db: float, seconds: float) -> void:
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	# Loudness is heard on the linear scale, so that is what moves evenly.
	_fade.tween_method(func(level: float) -> void: _ambient.volume_db = linear_to_db(level),
			db_to_linear(_ambient.volume_db), db_to_linear(to_db), seconds)


func _play(stream: AudioStream, volume_db: float, pitch: float = 1.0) -> void:
	if stream == null:
		return
	var player: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()


func _new_player(bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus if AudioServer.get_bus_index(bus) >= 0 else &"Master"
	add_child(player)
	return player
