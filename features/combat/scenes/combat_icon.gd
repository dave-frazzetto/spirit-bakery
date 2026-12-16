@tool
class_name CombatIcon
extends Control
## A small placeholder icon drawn in code (no texture needed): sword (damage), skull (death), shield (block),
## heart (heal), orb (mana), a crescent moon (Moonlight) or a downward chevron (the aimed enemy). Used by the
## play-outcome badge, the mana pool, the Moonlight counter and the aim chevron.

enum Shape { SWORD, SKULL, SHIELD, HEART, ORB, CHEVRON, MOON }

@export var shape: Shape = Shape.ORB:
	set(value):
		shape = value
		queue_redraw()
@export var color: Color = Color.WHITE:
	set(value):
		color = value
		queue_redraw()
## Orb only: false draws an empty ring (spent mana).
@export var filled: bool = true:
	set(value):
		filled = value
		queue_redraw()
@export var outline_color: Color = Color(0.05, 0.03, 0.08, 0.9)


func _draw() -> void:
	var s: float = minf(size.x, size.y)
	var o: Vector2 = (size - Vector2(s, s)) * 0.5
	match shape:
		Shape.SWORD:
			_poly(o, s, [Vector2(0.80, 0.08), Vector2(0.92, 0.20), Vector2(0.42, 0.70), Vector2(0.30, 0.58)])
			_poly(o, s, [Vector2(0.18, 0.56), Vector2(0.26, 0.48), Vector2(0.52, 0.74), Vector2(0.44, 0.82)])
			_poly(o, s, [Vector2(0.30, 0.66), Vector2(0.36, 0.72), Vector2(0.16, 0.92), Vector2(0.10, 0.86)])
		Shape.SKULL:
			draw_circle(o + Vector2(0.5, 0.42) * s, 0.36 * s, color)
			draw_rect(Rect2(o + Vector2(0.32, 0.58) * s, Vector2(0.36, 0.30) * s), color)
			draw_circle(o + Vector2(0.36, 0.44) * s, 0.10 * s, outline_color)
			draw_circle(o + Vector2(0.64, 0.44) * s, 0.10 * s, outline_color)
			draw_rect(Rect2(o + Vector2(0.46, 0.60) * s, Vector2(0.08, 0.10) * s), outline_color)
			for x: float in [0.40, 0.50, 0.60]:
				draw_line(o + Vector2(x, 0.76) * s, o + Vector2(x, 0.88) * s, outline_color, maxf(1.0, 0.04 * s))
		Shape.SHIELD:
			_poly(o, s, [Vector2(0.14, 0.12), Vector2(0.5, 0.04), Vector2(0.86, 0.12), Vector2(0.84, 0.52), Vector2(0.5, 0.94), Vector2(0.16, 0.52)])
		Shape.HEART:
			draw_circle(o + Vector2(0.31, 0.36) * s, 0.21 * s, color)
			draw_circle(o + Vector2(0.69, 0.36) * s, 0.21 * s, color)
			_poly(o, s, [Vector2(0.11, 0.42), Vector2(0.89, 0.42), Vector2(0.5, 0.9)])
		Shape.ORB:
			if filled:
				draw_circle(o + Vector2(0.5, 0.5) * s, 0.44 * s, color)
				draw_circle(o + Vector2(0.36, 0.34) * s, 0.12 * s, Color(1, 1, 1, 0.55))
			else:
				draw_circle(o + Vector2(0.5, 0.5) * s, 0.44 * s, Color(color, 0.15))
			draw_arc(o + Vector2(0.5, 0.5) * s, 0.44 * s, 0.0, TAU, 32, color if not filled else outline_color, maxf(1.5, 0.07 * s), true)
		Shape.MOON:
			_poly(o, s, _crescent())
		Shape.CHEVRON:
			# Drawn over the whole rect (not a square): a wide, flat V pointing down.
			var points := PackedVector2Array()
			for p: Vector2 in [Vector2(0.04, 0.06), Vector2(0.5, 0.56), Vector2(0.96, 0.06), Vector2(0.96, 0.44),
					Vector2(0.5, 0.96), Vector2(0.04, 0.44)]:
				points.append(p * size)
			draw_colored_polygon(points, color)
			points.append(points[0])
			draw_polyline(points, outline_color, maxf(1.5, 0.08 * minf(size.x, size.y)), true)


func _poly(o: Vector2, s: float, unit: Array[Vector2]) -> void:
	var points := PackedVector2Array()
	for p: Vector2 in unit:
		points.append(o + p * s)
	draw_colored_polygon(points, color)
	points.append(points[0])
	draw_polyline(points, outline_color, maxf(1.0, 0.05 * s), true)


## The crescent as unit-square points: the big circle minus a smaller one pushed to the upper right (the moon opens that way).
func _crescent() -> Array[Vector2]:
	var centre := Vector2(0.5, 0.5)
	var big: float = 0.44
	var small: float = 0.36
	var shift := Vector2(0.17, -0.17)
	var gap: float = shift.length()
	var dir: float = shift.angle()
	var along: float = (big * big - small * small + gap * gap) / (2.0 * gap)
	var half_angle: float = acos(along / big)
	var inner_angle: float = acos((gap - along) / small)
	var out: Array[Vector2] = []
	var steps: int = 16
	# The outer arc away from the opening, then the inner arc back.
	for i: int in steps + 1:
		out.append(centre + Vector2.from_angle(dir + half_angle + (TAU - 2.0 * half_angle) * i / steps) * big)
	# (The inner arc's two ends are the outer arc's ends: no duplicate points.)
	for i: int in range(1, steps):
		out.append(centre + shift + Vector2.from_angle(dir + PI + inner_angle - 2.0 * inner_angle * i / steps) * small)
	return out
