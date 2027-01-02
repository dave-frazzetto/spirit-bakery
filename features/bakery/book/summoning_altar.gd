@tool
class_name SummoningAltar
extends Control
## The spell book's night stage for an unknown familiar (Familiars section): a dim stone altar, an unlit chalk
## pentacle on the floor in front of it and a "?" silhouette floating above. Display only (no summoning yet).
## Placeholder art in hard pixels ([PixelBatch]); the line under it is a sibling label in the stage scene.

var _batch := PixelBatch.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 0.0 or h <= 0.0:
		return
	var cx: float = PixelBatch.snap(w * 0.5)
	var unit: float = minf(w, h)
	var px: float = PixelBatch.PIXEL
	# Chalk pentacle on the floor, seen at an angle.
	var chalk: Color = PixelBatch.colour("Dungeon cold shadow")
	var floor_c := Vector2(cx, PixelBatch.snap(h * 0.8))
	var r := Vector2(unit * 0.38, unit * 0.12)
	_batch.add_ring(floor_c, r, px, chalk)
	_batch.add_ring(floor_c, r - Vector2(px, px) * 3.0, px, chalk)
	var star := PackedVector2Array()
	for i: int in 6:
		var a: float = -PI * 0.5 + TAU * float((i * 2) % 5) / 5.0
		star.append(floor_c + Vector2(cos(a) * r.x * 0.86, sin(a) * r.y * 0.86))
	_batch.add_polyline(star, chalk)
	# Altar: a slab on a pillar.
	var dark: Color = PixelBatch.colour("Neutral dark")
	var stone: Color = PixelBatch.colour("Neutral shadow")
	var light: Color = PixelBatch.colour("Neutral base")
	var top_y: float = PixelBatch.snap(h * 0.5)
	var base_w: float = PixelBatch.snap(unit * 0.15) * 2.0
	var foot_y: float = PixelBatch.snap(h * 0.74)
	_batch.add_rect(Rect2(cx - base_w * 0.35, top_y, base_w * 0.7, foot_y - top_y).grow(px), dark)
	_batch.add_rect(Rect2(cx - base_w * 0.35, top_y, base_w * 0.7, foot_y - top_y), stone)
	_batch.add_rect(Rect2(cx - base_w * 0.35, top_y, px * 2.0, foot_y - top_y), light)
	for slab: Rect2 in [Rect2(cx - base_w * 0.5, foot_y - px * 5.0, base_w, px * 5.0), Rect2(cx - base_w * 0.62, top_y - px * 5.0, base_w * 1.24, px * 5.0)]:
		_batch.add_rect(slab.grow(px), dark)
		_batch.add_rect(slab, stone)
		_batch.add_rect(Rect2(slab.position, Vector2(slab.size.x, px)), light)
	# The "?" silhouette floating above.
	var sil := Vector2(cx, PixelBatch.snap(h * 0.24))
	var sr: float = unit * 0.075
	for grown: float in [px, 0.0]:
		var color: Color = chalk if grown > 0.0 else dark
		_batch.add_ellipse(sil + Vector2(0.0, sr * 1.3), Vector2(sr * 0.95 + grown, sr * 0.8 + grown), color)
		_batch.add_disc(sil, sr * 0.7 + grown, color)
	_batch.draw_on(self)
	var font: Font = get_theme_default_font()
	var fs: int = int(sr * 1.3)
	draw_string(font, Vector2(sil.x - sr, sil.y + sr * 1.3 + font.get_ascent(fs) * 0.4), "?", HORIZONTAL_ALIGNMENT_CENTER,
			sr * 2.0, fs, PixelBatch.colour("Witch purple light"))
