class_name ConfettiFx
extends CPUParticles2D
## Confetti raining down from a strip along the top of an area (shared juice: results screen celebration).
## Call [method rain] with the area size and the number of pieces alive at once; [method stop] lets the pieces
## already in the air finish falling.


## Starts raining over an area [param area_size] wide (this node sits at the area's top-left) with
## [param pieces] pieces alive at once. Zero pieces stops it.
func rain(area_size: Vector2, pieces: int) -> void:
	if pieces <= 0:
		emitting = false
		return
	position = Vector2(area_size.x * 0.5, -20.0)
	emission_rect_extents = Vector2(area_size.x * 0.5, 10.0)
	amount = pieces
	# Long enough to cross the area at the slowest fall speed.
	lifetime = maxf(2.5, area_size.y / maxf(1.0, initial_velocity_min + gravity.y * 1.2))
	preprocess = 0.0
	emitting = true


func stop() -> void:
	emitting = false
