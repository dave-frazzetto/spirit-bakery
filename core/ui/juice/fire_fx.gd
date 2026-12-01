class_name FireFx
extends CPUParticles2D
## Flames licking up from the edges of a rect (shared juice: combat sequence column, baking meter, results
## banner). CPU particles for the Compatibility renderer. Call [method emit_around] with the rect to burn around,
## then set [member emitting].


## Puts emission points every [param step] px along the left and right edges of [param rect] (and along its
## bottom edge when [param bottom], its top edge when [param top]), in this node's local coordinates.
func emit_around(rect: Rect2, step: float = 14.0, bottom: bool = true, top: bool = false) -> void:
	var points := PackedVector2Array()
	var y: float = rect.position.y
	while y <= rect.end.y:
		points.append(Vector2(rect.position.x, y))
		points.append(Vector2(rect.end.x, y))
		y += step
	var x: float = rect.position.x
	while x <= rect.end.x:
		if bottom:
			points.append(Vector2(x, rect.end.y))
		if top:
			points.append(Vector2(x, rect.position.y))
		x += step
	emission_points = points
