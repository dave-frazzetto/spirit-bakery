class_name MoonlightReveal
extends Node
## Presentation of the Moonlight meter's first appearance (PRD new-moonlight-meter onboarding): the meter grows upwards
## from its bottom edge, fading in, a blue-white sparkle trail rides the rising top edge, the moon icon pops when the
## trail reaches it, and a soft glow stays until [method settle_glow]. Pure presentation: whether it plays is the
## node-free [MoonlightOnboarding]; the scene awaits [method play] and Obi's lines. Tunables: [MoonlightRevealSettings].

const MASK_SHADER: Shader = preload("res://features/combat/scenes/moonlight_meter_mask.gdshader")
const GLOW_SCENE: PackedScene = preload("res://core/ui/juice/glow_fx.tscn")
const SOFT_DOT: Texture2D = preload("res://core/ui/juice/soft_dot.tres")

## Emitted when the growth is over (also when [method skip] cuts it short).
signal grown

var settings: MoonlightRevealSettings = MoonlightRevealSettings.new()

var _meter: MoonlightMeter
var _material: ShaderMaterial
var _sparkles: CPUParticles2D
var _glow: GlowFx
var _tween: Tween
var _popped: bool = false
var _growing: bool = false


func setup(meter: MoonlightMeter, reveal_settings: MoonlightRevealSettings) -> void:
	_meter = meter
	if reveal_settings != null:
		settings = reveal_settings


## Hides the meter (the fight starts without it). Keeps its place in the layout.
func conceal() -> void:
	_meter.set_concealed(true)


## Shows the meter at once, as in any other fight.
func show_now() -> void:
	_stop()
	_meter.set_concealed(false)


## Grows the meter upwards over [member MoonlightRevealSettings.reveal_time] and returns when it is whole. The glow
## starts as the growth ends and stays until [method settle_glow].
func play() -> void:
	_stop()
	_popped = false
	_growing = true
	var rect: Rect2 = _meter.get_global_rect()
	_material = ShaderMaterial.new()
	_material.shader = MASK_SHADER
	_set_edge(rect.end.y)
	_apply_mask(true)
	_meter.set_concealed(false)
	_meter.modulate.a = 0.0
	_sparkles = _make_sparkles(rect)
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_meter, "modulate:a", 1.0, settings.reveal_time * settings.fade_fraction)
	_tween.tween_method(_grow.bind(rect), 0.0, 1.0, settings.reveal_time).set_trans(settings.reveal_trans).set_ease(settings.reveal_ease)
	_tween.chain().tween_callback(_finish_growth)
	await grown


## Cuts a running growth short (the scene went instant): the meter is whole at once, no glow.
func skip() -> void:
	if _growing:
		_stop()
		_growing = false
		grown.emit()


func _finish_growth() -> void:
	_growing = false
	_apply_mask(false)
	_sparkles.emitting = false
	var dying: CPUParticles2D = _sparkles
	_sparkles = null
	get_tree().create_timer(settings.sparkle_lifetime).timeout.connect(dying.queue_free)
	if not _popped:
		_pop()
	_show_glow()
	grown.emit()


## Fades the glow out (Obi has spoken); returns when it is gone.
func settle_glow() -> void:
	if _glow == null or not is_instance_valid(_glow):
		return
	var glow: GlowFx = _glow
	_glow = null
	var tween: Tween = create_tween()
	tween.tween_property(glow, "modulate:a", 0.0, settings.glow_fade_seconds)
	await tween.finished
	glow.queue_free()


func _stop() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if _sparkles != null and is_instance_valid(_sparkles):
		_sparkles.queue_free()
	_sparkles = null
	if _glow != null and is_instance_valid(_glow):
		_glow.queue_free()
	_glow = null
	_apply_mask(false)
	_meter.modulate.a = 1.0


func _grow(progress: float, rect: Rect2) -> void:
	var edge: float = rect.end.y - rect.size.y * progress
	_set_edge(edge)
	if _sparkles != null and is_instance_valid(_sparkles):
		_sparkles.global_position = Vector2(rect.position.x + rect.size.x * 0.5, edge)
	var icon_bottom: float = _meter.get_icon_global_rect().end.y
	if not _popped and edge <= icon_bottom:
		_popped = true
		_pop()


func _pop() -> void:
	_meter.pop_icon(settings.icon_pop_seconds, settings.icon_pop_scale)


func _set_edge(y: float) -> void:
	if _material != null:
		_material.set_shader_parameter(&"edge_y", y)


## The mask material goes on the meter and every descendant draws with it (use_parent_material).
func _apply_mask(on: bool) -> void:
	_meter.material = _material if on else null
	for node: Node in _meter.find_children("*", "CanvasItem", true, false):
		(node as CanvasItem).use_parent_material = on


func _show_glow() -> void:
	_glow = GLOW_SCENE.instantiate() as GlowFx
	# A sibling of the meter: a container child would be laid out by the meter.
	_meter.get_parent().add_child(_glow)
	_glow.set_look(settings.glow_color, settings.glow_strength, settings.glow_pulse_speed)
	_glow.fit_around(_meter.size, _meter.position)
	_glow.modulate.a = 0.0
	create_tween().tween_property(_glow, "modulate:a", 1.0, settings.glow_fade_seconds)


func _make_sparkles(rect: Rect2) -> CPUParticles2D:
	var particles := CPUParticles2D.new()
	particles.texture = SOFT_DOT
	particles.amount = settings.sparkle_amount
	particles.lifetime = settings.sparkle_lifetime
	particles.color = settings.sparkle_color
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = Vector2(rect.size.x * 0.5, 3.0)
	particles.direction = Vector2(0.0, -1.0)
	particles.spread = 90.0
	particles.gravity = Vector2(0.0, 40.0)
	particles.initial_velocity_min = 10.0
	particles.initial_velocity_max = 60.0
	particles.scale_amount_min = settings.sparkle_size / 16.0
	particles.scale_amount_max = settings.sparkle_size / 8.0
	particles.local_coords = false
	particles.top_level = true
	particles.z_index = 5
	add_child(particles)
	particles.global_position = Vector2(rect.position.x + rect.size.x * 0.5, rect.end.y)
	particles.emitting = true
	return particles
