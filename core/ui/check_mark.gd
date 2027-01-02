@tool
class_name CheckMark
extends Control
## The tick (ok) or cross (not ok) of the UI set, at its own size in the middle of this control: end cards, day summary.

const TICK: Texture2D = preload("res://data/ui/ui_set/icons/tick.tres")
const CROSS: Texture2D = preload("res://data/ui/ui_set/icons/cross.tres")

@export var ok: bool = true:
	set(value):
		ok = value
		queue_redraw()
## Shown pale: nobody's fault.
@export var pale: bool = false:
	set(value):
		pale = value
		queue_redraw()


func _draw() -> void:
	var icon: Texture2D = TICK if ok else CROSS
	draw_texture(icon, ((size - icon.get_size()) * 0.5).floor(), Color(1, 1, 1, 0.5) if pale else Color.WHITE)
