class_name PuffFx
extends Node2D
## One-shot soft puffs of smoke or dust (shared juice: Pastry Time's ingredient drops and result pops, the purple smoke
## of a jinxed batch). Each puff is a CPUParticles2D built here that frees itself after it has faded; normal blending
## so dark smoke stays dark.

const DOT: Texture2D = preload("res://core/ui/juice/soft_dot.tres")

## Seconds a puff lives.
@export_range(0.1, 5.0) var lifetime: float = 0.9


## A puff of [param amount] particles at [param at] (local coordinates) in [param color]; [param size] scales the
## particles and their spread, [param rise] is how fast the smoke drifts up (pixels per second).
func puff(at: Vector2, color: Color, amount: int = 14, size: float = 1.0, rise: float = 60.0) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = at
	p.texture = DOT
	p.amount = maxi(amount, 1)
	p.lifetime = lifetime
	p.one_shot = true
	p.explosiveness = 0.9
	p.local_coords = true
	p.spread = 180.0
	p.gravity = Vector2(0.0, -rise)
	p.initial_velocity_min = 40.0 * size
	p.initial_velocity_max = 110.0 * size
	p.damping_min = 80.0
	p.damping_max = 140.0
	p.scale_amount_min = 1.2 * size
	p.scale_amount_max = 2.4 * size
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.5))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.9))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = fade
	p.color = color
	p.emitting = true
	add_child(p)
	get_tree().create_timer(lifetime + 0.3).timeout.connect(p.queue_free)
	return p


## Puffs alive right now.
func puff_count() -> int:
	return get_child_count()
