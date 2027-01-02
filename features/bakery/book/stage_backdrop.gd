@tool
class_name StageBackdrop
extends Panel
## What lies behind the right side of the spell book (PRD spell-book-planning FR-7), inside its brown cover. Paper: a page like
## the left one (recipes, upgrades). Night: a dark sky with small stars, for what is lit on it (star maps, the hexing circle).
## The overlay picks the mood per section with [method set_mood].

enum Mood { PAPER, NIGHT }

@export var mood: Mood = Mood.PAPER:
	set(value):
		mood = value
		_apply()
@export_range(0, 400) var star_count: int = 90:
	set(value):
		star_count = value
		queue_redraw()
## Palette colours of the small stars, from common to rare.
@export var star_colours: PackedStringArray = ["Dungeon cold shadow", "Dungeon cold shadow", "Dungeon cold base", "Witch white shadow"]

var _batch := PixelBatch.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply()


func set_mood(value: Mood) -> void:
	mood = value


func _apply() -> void:
	theme_type_variation = &"PanelNight" if mood == Mood.NIGHT else &"PanelPage"
	queue_redraw()


func _draw() -> void:
	if mood != Mood.NIGHT or star_colours.is_empty():
		return
	var colours: Array[Color] = []
	for title: String in star_colours:
		colours.append(PixelBatch.colour(title))
	var inside: Rect2 = Rect2(Vector2.ZERO, size).grow(-PixelBatch.PIXEL * 4.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in star_count:
		var at: Vector2 = inside.position + Vector2(rng.randf(), rng.randf()) * inside.size
		_batch.add_rect(Rect2(at, Vector2.ONE * PixelBatch.PIXEL), colours[rng.randi() % colours.size()])
	_batch.draw_on(self)
