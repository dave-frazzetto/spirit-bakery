class_name TabReveal
extends Node
## Animations of the spell book's bookmark ribbons: [method play_reveal] unfurls a newly unlocked ribbon from behind the
## page edge with a trail of sparkles, and [method start_pulse] makes a revealed ribbon glow softly until the player
## clicks it. Pure presentation: which tab is due and the flags are the node-free [BookTabs]. Everything is tunable here.

## Emitted when a reveal ends: true when it played to its end, false when it was cut short ([method stop_reveal],
## another reveal), so whoever awaits it always resumes.
signal reveal_ended(completed: bool)

@export_group("Reveal")
## Seconds the ribbon takes to unfurl.
@export_range(0.2, 5.0, 0.05) var reveal_time: float = 1.7
## Fraction of the reveal the fade-in takes.
@export_range(0.1, 1.0, 0.05) var fade_fraction: float = 0.6
@export var reveal_trans: Tween.TransitionType = Tween.TRANS_SINE
@export var reveal_ease: Tween.EaseType = Tween.EASE_OUT
@export_group("Sparkles")
@export var sparkle_color: Color = Color(1.0, 0.86, 0.45, 1.0)
@export_range(1, 200) var sparkle_amount: int = 36
@export_range(0.1, 3.0, 0.05) var sparkle_lifetime: float = 0.9
@export_range(1.0, 40.0, 0.5) var sparkle_size: float = 8.0
@export var sparkle_texture: Texture2D = preload("res://core/ui/juice/soft_dot.tres")
@export_group("Pulse")
## Colour multiplier of the ribbon at the brightest point of the pulse (above 1 brightens).
@export var pulse_color: Color = Color(1.6, 1.4, 0.9, 1.0)
@export_range(0.2, 4.0, 0.05) var pulse_period: float = 1.3
@export_group("")

var _pulses: Dictionary[Control, Tween] = {}
var _reveal_tween: Tween = null
var _sparkles: CPUParticles2D = null
var _revealing: bool = false


func is_revealing() -> bool:
	return _revealing


## Unfurls [param ribbon] (already visible in its box) from its left edge, fading in, with sparkles at its growing edge.
## Input is never blocked.
func play_reveal(ribbon: Control) -> void:
	stop_reveal()
	_revealing = true
	ribbon.pivot_offset = Vector2(0.0, ribbon.size.y * 0.5)
	ribbon.scale = Vector2(0.0, 1.0)
	ribbon.self_modulate = Color(1, 1, 1, 0)
	_sparkles = _make_sparkles(ribbon)
	_reveal_tween = create_tween().set_parallel(true)
	_reveal_tween.tween_property(ribbon, "scale:x", 1.0, reveal_time).set_trans(reveal_trans).set_ease(reveal_ease)
	_reveal_tween.tween_property(ribbon, "self_modulate:a", 1.0, reveal_time * fade_fraction)
	_reveal_tween.tween_method(_move_sparkles.bind(ribbon), 0.0, 1.0, reveal_time).set_trans(reveal_trans).set_ease(reveal_ease)
	_reveal_tween.chain().tween_callback(_finish_reveal)


## Ends a running reveal at once (the ribbon fully shown).
func stop_reveal() -> void:
	var was_revealing: bool = _revealing
	if _reveal_tween != null and _reveal_tween.is_valid():
		_reveal_tween.kill()
	_reveal_tween = null
	if _sparkles != null and is_instance_valid(_sparkles):
		_sparkles.queue_free()
	_sparkles = null
	_revealing = false
	if was_revealing:
		reveal_ended.emit(false)


func start_pulse(ribbon: Control) -> void:
	stop_pulse(ribbon)
	var tween: Tween = create_tween().set_loops()
	tween.tween_property(ribbon, "self_modulate", pulse_color, pulse_period * 0.5).set_trans(Tween.TRANS_SINE)
	tween.tween_property(ribbon, "self_modulate", Color.WHITE, pulse_period * 0.5).set_trans(Tween.TRANS_SINE)
	_pulses[ribbon] = tween


func stop_pulse(ribbon: Control) -> void:
	var tween: Tween = _pulses.get(ribbon)
	if tween != null and tween.is_valid():
		tween.kill()
	_pulses.erase(ribbon)
	if is_instance_valid(ribbon):
		ribbon.self_modulate = Color.WHITE


func is_pulsing(ribbon: Control) -> bool:
	return _pulses.has(ribbon)


## Stops every pulse and any reveal, leaving ribbons plain and fully shown.
func stop_all(ribbons: Array[Control]) -> void:
	stop_reveal()
	for ribbon: Control in ribbons:
		stop_pulse(ribbon)
		ribbon.scale = Vector2.ONE


func _finish_reveal() -> void:
	_revealing = false
	if _sparkles != null:
		_sparkles.emitting = false
		get_tree().create_timer(sparkle_lifetime).timeout.connect(_sparkles.queue_free)
		_sparkles = null
	reveal_ended.emit(true)


func _make_sparkles(ribbon: Control) -> CPUParticles2D:
	var particles := CPUParticles2D.new()
	particles.texture = sparkle_texture
	particles.amount = sparkle_amount
	particles.lifetime = sparkle_lifetime
	particles.color = sparkle_color
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = Vector2(4.0, ribbon.size.y * 0.5)
	particles.direction = Vector2(0.0, -1.0)
	particles.spread = 180.0
	particles.gravity = Vector2(0.0, 30.0)
	particles.initial_velocity_min = 10.0
	particles.initial_velocity_max = 50.0
	particles.scale_amount_min = sparkle_size / 16.0
	particles.scale_amount_max = sparkle_size / 8.0
	particles.local_coords = false
	particles.top_level = true
	particles.z_index = 5
	add_child(particles)
	particles.global_position = ribbon.global_position + Vector2(0.0, ribbon.size.y * 0.5)
	particles.emitting = true
	return particles


## Sparkles follow the growing edge of the ribbon.
func _move_sparkles(progress: float, ribbon: Control) -> void:
	if _sparkles == null or not is_instance_valid(_sparkles) or not is_instance_valid(ribbon):
		return
	var origin: Vector2 = ribbon.global_position
	# The ribbon grows by scale from its left edge: its right edge is the growing edge.
	_sparkles.global_position = Vector2(origin.x + ribbon.size.x * ribbon.scale.x, origin.y + ribbon.size.y * 0.5)
