class_name SequenceJuice
extends Control
## Sequence-length VFX laid over the sequence column (it fills its parent; mouse ignored). Call
## [method set_length] whenever the shown sequence changes. Tiers (thresholds are exports):
## 0-1 nothing; 2-3 a pulsing glow; 4-6 glow + fire around the column; 7+ glow + fire + fireworks, and
## [method is_shaking] tells the column to shake its cards. Uses CPU particles (Compatibility renderer, web).

signal tier_changed(tier: Tier)

enum Tier { NONE, GLOW, FIRE, FIREWORKS }

@export_group("Thresholds")
@export_range(1, 30) var glow_min_length: int = 2
@export_range(1, 30) var fire_min_length: int = 4
@export_range(1, 30) var fireworks_min_length: int = 7
@export_group("Look")
@export var glow_color: Color = Color(1.0, 0.82, 0.4)
@export var fire_glow_color: Color = Color(1.0, 0.5, 0.15)
@export var fireworks_glow_color: Color = Color(1.0, 0.4, 0.85)
@export_range(0.0, 3.0) var glow_intensity: float = 0.9
## Seconds between firework bursts at the top tier.
@export_range(0.05, 3.0) var fireworks_interval: float = 0.4
## Maximum card rotation while shaking, in degrees.
@export_range(0.0, 15.0) var shake_degrees: float = 2.5

@onready var _glow: ColorRect = %Glow
@onready var _fire: CPUParticles2D = %Fire
@onready var _fireworks: Node2D = %Fireworks
@onready var _burst_template: CPUParticles2D = %BurstTemplate

var tier: Tier = Tier.NONE
var length: int = 0
var _material: ShaderMaterial
var _firework_timer: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Own copy: the tier and the size write shader parameters, and the scene's material is shared by every instance.
	_glow.material = _glow.material.duplicate()
	_material = _glow.material as ShaderMaterial
	_burst_template.emitting = false
	resized.connect(_layout)
	_layout()
	_apply()


## Number of entries currently shown in the sequence.
func set_length(value: int) -> void:
	length = maxi(0, value)
	var next: Tier = tier_for(length)
	if next != tier:
		tier = next
		_apply()
		tier_changed.emit(tier)


func tier_for(value: int) -> Tier:
	if value >= fireworks_min_length:
		return Tier.FIREWORKS
	if value >= fire_min_length:
		return Tier.FIRE
	if value >= glow_min_length:
		return Tier.GLOW
	return Tier.NONE


func is_glowing() -> bool:
	return _glow.visible


func is_burning() -> bool:
	return _fire.emitting


func is_shaking() -> bool:
	return tier == Tier.FIREWORKS


## Firework bursts alive right now.
func get_firework_count() -> int:
	return _fireworks.get_child_count()


## Rotation (radians) a shaking card at [param index] should have at time [param t] seconds.
func shake_angle(index: int, t: float) -> float:
	if not is_shaking():
		return 0.0
	return deg_to_rad(shake_degrees) * sin(t * 38.0 + index * 1.9) * (0.6 + 0.4 * sin(t * 7.0 + index))


func _process(delta: float) -> void:
	if tier != Tier.FIREWORKS:
		return
	_firework_timer -= delta
	if _firework_timer <= 0.0:
		_firework_timer = fireworks_interval * _rng.randf_range(0.6, 1.3)
		spawn_firework()


## One firework burst at a random spot over the cards (below the title, hint and "Next" labels).
func spawn_firework() -> void:
	var burst: CPUParticles2D = _burst_template.duplicate() as CPUParticles2D
	burst.position = Vector2(_rng.randf_range(0.15, 0.85) * size.x, _rng.randf_range(0.3, 0.85) * size.y)
	burst.color = Color.from_hsv(_rng.randf(), 0.75, 1.0)
	burst.one_shot = true
	burst.emitting = true
	_fireworks.add_child(burst)
	get_tree().create_timer(burst.lifetime + 0.3).timeout.connect(burst.queue_free)


func _apply() -> void:
	if not is_node_ready():
		return
	_glow.visible = tier != Tier.NONE
	var color: Color = glow_color
	if tier == Tier.FIRE:
		color = fire_glow_color
	elif tier == Tier.FIREWORKS:
		color = fireworks_glow_color
	_material.set_shader_parameter(&"glow_color", color)
	_material.set_shader_parameter(&"intensity", glow_intensity * (1.0 + 0.35 * maxi(0, tier - 1)))
	_material.set_shader_parameter(&"pulse_speed", 3.0 + 2.0 * tier)
	_fire.emitting = tier >= Tier.FIRE
	if tier < Tier.FIREWORKS:
		for burst: Node in _fireworks.get_children():
			burst.queue_free()
		_firework_timer = 0.0


## Fits the glow around the column and puts the fire's emission points along its left, right and bottom edges.
func _layout() -> void:
	var margin: float = float(_material.get_shader_parameter(&"margin")) if _material != null else 26.0
	_glow.position = Vector2(-margin, -margin)
	_glow.size = size + Vector2(margin, margin) * 2.0
	if _material != null:
		_material.set_shader_parameter(&"size_px", _glow.size)
	var points := PackedVector2Array()
	var step: float = 14.0
	var y: float = size.y * 0.25
	while y <= size.y:
		points.append(Vector2(0.0, y))
		points.append(Vector2(size.x, y))
		y += step
	var x: float = 0.0
	while x <= size.x:
		points.append(Vector2(x, size.y))
		x += step
	_fire.emission_points = points
