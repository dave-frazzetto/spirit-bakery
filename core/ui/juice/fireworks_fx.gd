class_name FireworksFx
extends Node2D
## Spawns one-shot firework bursts (shared juice: combat sequence column at the top tier, results screen
## celebration). Each burst is an instance of [member burst_scene] that frees itself after it has faded.

## One burst: a one-shot CPUParticles2D.
@export var burst_scene: PackedScene = preload("res://core/ui/juice/firework_burst.tscn")
## Saturation and value of the random burst colours.
@export_range(0.0, 1.0) var saturation: float = 0.75
@export_range(0.0, 1.0) var value: float = 1.0
## Burst size multiplier (1 = the combat look).
@export_range(0.2, 5.0) var burst_scale: float = 1.0

var _rng := RandomNumberGenerator.new()


## One burst at [param at] (local coordinates), random hue unless [param color] is given.
func spawn(at: Vector2, color: Color = Color(0, 0, 0, 0)) -> CPUParticles2D:
	var burst: CPUParticles2D = burst_scene.instantiate() as CPUParticles2D
	burst.position = at
	burst.scale = Vector2.ONE * burst_scale
	burst.color = color if color.a > 0.0 else Color.from_hsv(_rng.randf(), saturation, value)
	burst.one_shot = true
	burst.emitting = true
	add_child(burst)
	get_tree().create_timer(burst.lifetime + 0.3).timeout.connect(burst.queue_free)
	return burst


## Bursts alive right now.
func burst_count() -> int:
	return get_child_count()


func clear() -> void:
	for burst: Node in get_children():
		burst.queue_free()


func random() -> RandomNumberGenerator:
	return _rng
