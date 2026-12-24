class_name CombatSfx
extends Node
## Plays a sound for every combat ability that resolves (one per ACTIVATION event), chosen by the card's kind
## or the enemy action's intent. A small pool of players on the SFX bus lets replays overlap.

## LOCK: the reserve meter's dull clunk when a spender's payment is locked.
enum Sound { ATTACK, BLOCK, UTILITY, LOCK }

@export var sounds: CombatSfxSet
## Players in the pool (sounds that overlap beyond this steal the oldest voice).
@export_range(1, 16) var voices: int = 6
@export var bus: StringName = &"SFX"

## The last sounds played, oldest first (tests and debugging; capped at [constant HISTORY_SIZE]).
var history: Array[Sound] = []
const HISTORY_SIZE := 64
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	for i: int in voices:
		var player := AudioStreamPlayer.new()
		player.bus = bus if AudioServer.get_bus_index(bus) >= 0 else &"Master"
		add_child(player)
		_players.append(player)


## Which sound an ACTIVATION event makes: enemy actions by intent, player cards by kind.
static func sound_for(event: CombatEvent) -> Sound:
	if event.action != null:
		match event.action.intent:
			EnemyActionData.Intent.ATTACK, EnemyActionData.Intent.DEBUFF:
				return Sound.ATTACK
			EnemyActionData.Intent.DEFEND:
				return Sound.BLOCK
			_:
				return Sound.UTILITY
	if event.entry != null and event.entry.card != null:
		match event.entry.card.kind:
			CardData.Kind.ATTACK:
				return Sound.ATTACK
			CardData.Kind.DEFENSE:
				return Sound.BLOCK
	return Sound.UTILITY


## Plays the sound of an ACTIVATION event; later replay positions sound higher.
func play_activation(event: CombatEvent) -> void:
	play(sound_for(event), maxi(0, event.entry_index))


func play(sound: Sound, step: int = 0) -> void:
	history.append(sound)
	if history.size() > HISTORY_SIZE:
		history.pop_front()
	if sounds == null or _players.is_empty():
		return
	var stream: AudioStream = _stream_of(sound)
	if stream == null:
		return
	var player: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = stream
	player.volume_db = sounds.volume_db
	var semitones: float = sounds.semitones_per_step * mini(step, sounds.max_pitch_steps)
	player.pitch_scale = pow(2.0, semitones / 12.0) * (1.0 + _rng.randf_range(-sounds.pitch_variation, sounds.pitch_variation))
	player.play()


func _stream_of(sound: Sound) -> AudioStream:
	match sound:
		Sound.ATTACK:
			return sounds.attack
		Sound.BLOCK:
			return sounds.block
		Sound.LOCK:
			return sounds.lock
	return sounds.utility
