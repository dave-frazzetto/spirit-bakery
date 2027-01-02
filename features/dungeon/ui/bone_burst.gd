class_name BoneBurst
extends Control
## The bones-earned juice: little bones pop out of the defeated enemies' screen positions and fly in arcs to
## the HUD bone counter. Every bone that lands emits [signal bone_landed] (the HUD counts it up) and plays a
## short "dlin" whose pitch climbs with each bone, so a big haul rings out as a rising cascade.
## Presentation only; the bones are already in the [RunState] when it starts.

## One bone reached the counter. [param value]: bones it carries; [param step]: 0 for the first one.
signal bone_landed(value: int, step: int)
## Every bone of the burst has landed.
signal finished

## The bone of the HUD's counter.
const BONE: Texture2D = preload("res://data/ui/ui_set/icons/bone.tres")

@export var dlin_sound: AudioStream
## At most this many icons fly; a bigger amount is shared out among them.
@export_range(1, 80) var max_icons: int = 24
## Seconds of the outward pop before the flight.
@export_range(0.0, 1.0, 0.01) var pop_seconds: float = 0.18
## Pixels the bones scatter out of the enemy before flying.
@export_range(0.0, 300.0, 1.0) var pop_radius: float = 90.0
## Seconds of each bone's flight to the counter.
@export_range(0.05, 3.0, 0.01) var flight_seconds: float = 0.55
## Seconds between two bones leaving ...
@export_range(0.0, 0.5, 0.005) var stagger_seconds: float = 0.07
## ... but the whole burst never takes longer than this to leave (big hauls stagger faster).
@export_range(0.1, 5.0, 0.05) var max_stagger_total: float = 1.2
## How high (pixels) the flight arc bulges above the straight line.
@export_range(0.0, 600.0, 1.0) var arc_height: float = 220.0
@export_group("Sound")
## Semitones the dlin rises for every bone that lands ...
@export_range(0.0, 4.0, 0.05) var semitones_per_bone: float = 1.0
## ... up to this many steps (then it stays on the top note).
@export_range(0, 48) var max_pitch_steps: int = 14
@export_range(-40.0, 12.0, 0.5) var volume_db: float = -4.0
@export_range(1, 16) var voices: int = 8
@export var bus: StringName = &"SFX"

## Pitch scales played so far (tests and debugging).
var played_pitches: Array[float] = []
var _players: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _in_flight: int = 0
var _landed: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i: int in voices:
		var player := AudioStreamPlayer.new()
		player.bus = bus if AudioServer.get_bus_index(bus) >= 0 else &"Master"
		add_child(player)
		_players.append(player)


func is_flying() -> bool:
	return _in_flight > 0


## Number of icons for [param amount] bones.
func icon_count(amount: int) -> int:
	return clampi(amount, 0, max_icons)


## Pitch scale of the [param step]-th dlin (0 = first).
func pitch_for(step: int) -> float:
	return pow(2.0, semitones_per_bone * mini(step, max_pitch_steps) / 12.0)


## Flies [param amount] bones from [param from_points] (screen positions, used in turn) to [param target]
## (screen position of the counter). With [param instant] every bone lands at once, silently. Awaitable.
func fly(from_points: Array[Vector2], amount: int, target: Vector2, instant: bool = false) -> void:
	var count: int = icon_count(amount)
	if count <= 0:
		return
	if from_points.is_empty():
		from_points = [size * 0.5]
	_landed = 0
	if instant:
		for i: int in count:
			bone_landed.emit(_share(amount, count, i), i)
		finished.emit()
		return
	var stagger: float = minf(stagger_seconds, max_stagger_total / float(count))
	_in_flight += count
	for i: int in count:
		_launch(from_points[i % from_points.size()], target, i * stagger, _share(amount, count, i))
	while _in_flight > 0 and is_inside_tree():
		await get_tree().process_frame
	finished.emit()


## Bones carried by icon [param index]: the amount spread evenly, the first icons take the remainder.
static func _share(amount: int, count: int, index: int) -> int:
	return amount / count + (1 if index < amount % count else 0)


func _launch(from: Vector2, target: Vector2, delay: float, value: int) -> void:
	var bone := TextureRect.new()
	bone.texture = BONE
	bone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bone)
	bone.size = BONE.get_size()
	bone.pivot_offset = bone.size * 0.5
	bone.position = from - bone.size * 0.5
	bone.scale = Vector2.ZERO
	bone.rotation = _rng.randf_range(-PI, PI)
	var scatter: Vector2 = from + Vector2.from_angle(_rng.randf_range(-PI, 0.0)) * _rng.randf_range(0.4, 1.0) * pop_radius
	var tween: Tween = bone.create_tween()
	tween.tween_interval(delay)
	tween.set_parallel(true)
	tween.tween_property(bone, ^"scale", Vector2.ONE * 1.2, pop_seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(bone, ^"position", scatter - bone.size * 0.5, pop_seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.set_parallel(false)
	var spin: float = bone.rotation + _rng.randf_range(2.0, 4.0) * PI * (1.0 if _rng.randf() < 0.5 else -1.0)
	tween.tween_method(_fly_step.bind(bone, scatter, target, bone.rotation, spin), 0.0, 1.0, flight_seconds) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(_land.bind(bone, value))


func _fly_step(t: float, bone: Control, from: Vector2, to: Vector2, spin_from: float, spin_to: float) -> void:
	var control: Vector2 = (from + to) * 0.5 + Vector2(0, -arc_height)
	var p: Vector2 = from.lerp(control, t).lerp(control.lerp(to, t), t)
	bone.position = p - bone.size * 0.5
	bone.rotation = lerpf(spin_from, spin_to, t)
	bone.scale = Vector2.ONE * lerpf(1.2, 0.7, t)


func _land(bone: Control, value: int) -> void:
	bone.queue_free()
	var step: int = _landed
	_landed += 1
	_in_flight -= 1
	_play_dlin(step)
	bone_landed.emit(value, step)


func _play_dlin(step: int) -> void:
	var pitch: float = pitch_for(step)
	played_pitches.append(pitch)
	if dlin_sound == null or _players.is_empty():
		return
	var player: AudioStreamPlayer = _players[_next_voice]
	_next_voice = (_next_voice + 1) % _players.size()
	player.stream = dlin_sound
	player.volume_db = volume_db
	player.pitch_scale = pitch * (1.0 + _rng.randf_range(-0.01, 0.01))
	player.play()
