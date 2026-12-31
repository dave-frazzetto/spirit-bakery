extends SceneTree
## Draws the status badge icons into assets/art/statuses/ (one PNG per status id of data/statuses), 128 x 128.
## The look is deliberately flat and plain, chosen by the owner: solid colours, one thick dark outline, no shading, no
## glints. Real art replaces a PNG file by file; the status's `icon` points at it.
## Existing files are kept (real art may have replaced them); pass `-- --force` to redraw them all.
## Run: $GODOT --headless --path . -s tools/art/build_status_icons.gd   (then --import so Godot picks the PNGs up)
## Drawing helpers: icon_canvas.gd.

const OUT_DIR := "res://assets/art/statuses/"
const SIZE := 128
const SUPERSAMPLE := 4
const Ownership := preload("res://tools/art/art_ownership.gd")
const Canvas := preload("res://tools/art/icon_canvas.gd")
const ArtPalette := preload("res://tools/art/art_palette.gd")

## Thick outline of every flat icon.
const FD := 3.4

## Per status: [base colour, dark outline colour, light tone]. Poison takes the palette's reds ([method _flat_poison]).
const PAL := {
	"frail": [Color(0.7, 0.6, 0.85), Color(0.25, 0.16, 0.38), Color(0.88, 0.8, 0.97)],
	"sleep": [Color(0.55, 0.55, 0.95), Color(0.14, 0.14, 0.4), Color(0.8, 0.8, 1.0)],
	"tempted": [Color(0.95, 0.55, 0.85), Color(0.4, 0.1, 0.34), Color(1.0, 0.82, 0.95)],
	"craving": [Color(0.95, 0.4, 0.6), Color(0.43, 0.07, 0.2), Color(1.0, 0.72, 0.8)],
	"rally": [Color(0.92, 0.5, 0.25), Color(0.4, 0.14, 0.04), Color(1.0, 0.8, 0.45)],
	"recoil": [Color(0.55, 0.78, 0.95), Color(0.1, 0.24, 0.42), Color(0.85, 0.95, 1.0)],
}

const STEEL_DARK := Color(0.6, 0.64, 0.76)
const GOLD := Color(1.0, 0.9, 0.45)
const GOLD_DARK := Color(0.72, 0.5, 0.12)
const WOOD := Color(0.62, 0.4, 0.22)

## Moonlight is a meter, its badge is never drawn in a fight: it keeps the plain orb (a disc, a dark rim, a small glint).
const MOON_ORB := Color(0.68, 0.82, 1.0)
const RIM := Color(0.05, 0.03, 0.08, 0.9)
const GLINT := Color(1, 1, 1, 0.55)


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var force: bool = OS.get_cmdline_user_args().has("--force")
	var icons: Dictionary = {
		"frail": _flat_frail, "poison": _flat_poison, "sleep": _flat_sleep, "rally": _flat_rally, "recoil": _flat_recoil,
		"tempted": _flat_sword.bind("tempted", false), "craving": _flat_sword.bind("craving", true),
		"moonlight": _moon_orb, "haunt": _flat_haunt, "stunned": _flat_stunned,
	}
	for id: String in icons:
		var path: String = OUT_DIR + id + ".png"
		if FileAccess.file_exists(path) and not force:
			print("%s: kept" % path)
			continue
		var draw: Callable = icons[id]
		var image: Image = draw.call()
		var error: Error = Ownership.new().save_png(image, path)
		print("%s: %s" % [path, "ok" if error == OK else error_string(error)])
	quit()


func _moon_orb() -> Image:
	var c := Canvas.new(SIZE, SUPERSAMPLE)
	var centre := Vector2(64, 64)
	c.fill(Canvas.circle(centre, 0.44 * SIZE + 0.035 * SIZE), RIM)
	c.fill(Canvas.circle(centre, 0.44 * SIZE - 0.035 * SIZE), MOON_ORB)
	c.fill(Canvas.circle(Vector2(0.36, 0.34) * SIZE, 0.12 * SIZE), GLINT)
	return c.finish()


#region Icons
## Haunt: a little ghost with hollow eyes, in the colours of the project palette only.
func _flat_haunt() -> Image:
	var palette := ArtPalette.new()
	var body: Color = palette.named("Witch white base")
	var shade: Color = palette.named("Witch purple light")
	var line: Color = palette.named("Witch purple dark")
	var c := Canvas.new()
	var sheet: PackedVector2Array = Canvas.ghost(Vector2(64, 64), 104.0)
	c.fill(sheet, shade, 5.0, line)
	c.fill_clip(Canvas.ellipse(Vector2(56, 50), Vector2(44, 52)), body, sheet)
	for x: float in [48.0, 78.0]:
		c.fill(Canvas.ellipse(Vector2(x, 54), Vector2(8.0, 12.0)), line)
	c.fill(Canvas.ellipse(Vector2(63, 80), Vector2(7.0, 9.0)), line)
	var image: Image = c.finish()
	Canvas.snap(image, [body, shade, line])
	return image


## Stunned (an intent, not a status: `data/combat/intent_icon_set.tres`): three stars circling, palette colours only.
func _flat_stunned() -> Image:
	var palette := ArtPalette.new()
	var body: Color = palette.named("Moonlight yellow base")
	var shade: Color = palette.named("Moonlight yellow shadow")
	var ring: Color = palette.named("Witch purple light")
	var line: Color = palette.named("Neutral dark")
	var c := Canvas.new()
	var orbit := PackedVector2Array()
	for i: int in 65:
		orbit.append(Vector2(64, 76) + Vector2(cos(TAU * i / 64.0) * 48.0, sin(TAU * i / 64.0) * 22.0))
	for band: PackedVector2Array in Canvas.polyline_band(orbit, 13.0):
		c.fill(band, line)
	for band: PackedVector2Array in Canvas.polyline_band(orbit, 6.0):
		c.fill(band, ring)
	for spec: Vector3 in [Vector3(66, 42, 34), Vector3(28, 86, 25), Vector3(98, 88, 25)]:
		var at := Vector2(spec.x, spec.y)
		c.fill(Canvas.star(at, spec.z, spec.z * 0.48), shade, 5.0, line)
		c.fill_clip(Canvas.star(at - Vector2(3, 3), spec.z, spec.z * 0.48), body, Canvas.star(at, spec.z, spec.z * 0.48))
	var image: Image = c.finish()
	Canvas.snap(image, [body, shade, ring, line])
	return image


## Frail: a cracked shield with a snapped sword across it.
func _flat_frail() -> Image:
	var id := "frail"
	var c := Canvas.new()
	var sh: PackedVector2Array = _xf(_shield(14, 116, 40), 0.0, Vector2(64, 64), Vector2(-4, 4))
	c.fill(sh, _base(id), FD, _dark(id))
	c.fill(_shrink(sh, 10.0), _light(id))
	c.fill_clip(_stroke(PackedVector2Array([Vector2(56, 18), Vector2(46, 42), Vector2(62, 58), Vector2(48, 80), Vector2(58, 100)]), 4.6), _dark(id), sh)
	var rot: float = deg_to_rad(42.0)
	var pivot := Vector2(64, 70)
	var blade := PackedVector2Array([Vector2(57, 92), Vector2(57, 34), Vector2(61, 26), Vector2(64, 36), Vector2(69, 24), Vector2(73, 34), Vector2(73, 92)])
	var tip := PackedVector2Array([Vector2(58, 16), Vector2(58, 8), Vector2(65, -6), Vector2(72, 8), Vector2(72, 16), Vector2(67, 12), Vector2(63, 17)])
	c.fill(_xf(Canvas.rrect(Rect2(60, 102, 10, 22), 4.0), rot, pivot), WOOD, FD, _dark(id))
	c.fill(_xf(blade, rot, pivot), Color(0.9, 0.92, 0.97), FD, _dark(id))
	c.fill(_xf(Canvas.rrect(Rect2(40, 92, 50, 11), 5.0), rot, pivot), _base(id), FD, _dark(id))
	c.fill(_xf(Canvas.circle(Vector2(65, 127), 6.0), rot, pivot), _base(id), FD, _dark(id))
	c.fill(_xf(tip, rot, pivot), Color(0.9, 0.92, 0.97), FD, _dark(id))
	return c.finish()


## Poison: a skull-marked bottle of red liquid.
func _flat_poison() -> Image:
	var palette := ArtPalette.new()
	var base: Color = palette.named("Parasite red base")
	var dark: Color = palette.named("Parasite red dark")
	var glass: Color = palette.named("Witch white base")
	var c := Canvas.new()
	var body: PackedVector2Array = Canvas.union(Canvas.ellipse(Vector2(64, 82), Vector2(38, 32)), Canvas.rrect(Rect2(52, 24, 24, 38), 5.0))
	c.fill(Canvas.rrect(Rect2(50, 8, 28, 16), 5.0), WOOD, FD, dark)
	c.fill(body, glass, FD, dark)
	c.fill_clip(Canvas.ellipse(Vector2(64, 120), Vector2(60, 56)), base, body)
	var skull: PackedVector2Array = Canvas.union(Canvas.circle(Vector2(66, 86), 15.0), Canvas.rrect(Rect2(57, 92, 18, 16), 4.0))
	c.fill(skull, palette.named("Witch white light"), 2.8, dark)
	c.fill(Canvas.ellipse(Vector2(60, 86), Vector2(4.2, 5.2)), dark)
	c.fill(Canvas.ellipse(Vector2(72, 86), Vector2(4.2, 5.2)), dark)
	c.fill(PackedVector2Array([Vector2(66, 92), Vector2(63.5, 96), Vector2(68.5, 96)]), dark)
	for x: float in [62.0, 66.0, 70.0]:
		c.fill(Canvas.capsule(Vector2(x, 99), Vector2(x, 105), 1.4), dark)
	for b: Vector3 in [Vector3(96, 40, 7), Vector3(106, 22, 5), Vector3(24, 34, 5)]:
		c.fill(Canvas.circle(Vector2(b.x, b.y), b.z), base, 2.6, dark)
	return c.finish()


## Sleep: three Zs.
func _flat_sleep() -> Image:
	var id := "sleep"
	var c := Canvas.new()
	for spec: Array in [[18.0, 56.0, 56.0, 52.0, 17.0], [62.0, 28.0, 36.0, 34.0, 11.0], [96.0, 8.0, 22.0, 21.0, 7.0]]:
		c.fill(_soft(_z(spec[0], spec[1], spec[2], spec[3], spec[4]), 2.0), _base(id), FD, _dark(id))
	return c.finish()


## Rally: a sword and three "attack up" chevrons on its right.
func _flat_rally() -> Image:
	var id := "rally"
	var c := Canvas.new()
	var o := Vector2(-16, 0)
	var blade := PackedVector2Array([Vector2(64, 6), Vector2(75, 20), Vector2(75, 76), Vector2(53, 76), Vector2(53, 20)])
	c.fill(_mv(Canvas.rrect(Rect2(58, 86, 12, 22), 4.0), o), WOOD, FD, _dark(id))
	c.fill(_mv(blade, o), Color(0.9, 0.92, 0.97), FD, _dark(id))
	c.fill(_mv(Canvas.rrect(Rect2(36, 74, 56, 12), 5.0), o), _base(id), FD, _dark(id))
	c.fill(_mv(Canvas.circle(Vector2(64, 112), 7.0), o), _base(id), FD, _dark(id))
	for k in 3:
		var y: float = 96.0 - k * 26.0
		var chev := PackedVector2Array([Vector2(104, y - 18), Vector2(120, y - 4), Vector2(120, y + 8), Vector2(104, y - 6), Vector2(88, y + 8), Vector2(88, y - 4)])
		c.fill(_soft(chev, 1.5), _light(id) if k == 2 else _base(id), FD, _dark(id))
	return c.finish()


## Recoil: a spiked shield.
func _flat_recoil() -> Image:
	var id := "recoil"
	var c := Canvas.new()
	c.fill(Canvas.star(Vector2(64, 64), 58.0, 38.0, 10, -PI / 2.0 + PI / 10.0), STEEL_DARK, FD, _dark(id))
	c.fill(Canvas.circle(Vector2(64, 64), 38.0), _base(id), FD, _dark(id))
	c.fill(Canvas.circle(Vector2(64, 64), 26.0), _light(id), FD, _dark(id))
	c.fill(Canvas.circle(Vector2(64, 64), 11.0), GOLD, FD, GOLD_DARK)
	return c.finish()


## Tempted (a confused sword) and Craving (its stronger self: gold horned guard, "more" badge): a plain sword tilted across a big
## spiral. [param power] is the stronger look.
func _flat_sword(id: String, power: bool) -> Image:
	var c := Canvas.new()
	var rot: float = deg_to_rad(18.0)
	var piv := Vector2(64, 64)
	var centre := Vector2(64, 62)
	var spiral_col: Color = Color(0.92, 0.32, 0.52) if power else Color(0.93, 0.45, 0.8)
	c.fill(_stroke(_spiral(centre, 58.0, 2.0, 80), 7.0), spiral_col, 3.2, _dark(id))
	var top: float = 4.0 if power else 12.0
	var hw: float = 14.0 if power else 12.0
	var blade := PackedVector2Array([Vector2(64, top), Vector2(64 + hw, top + 18.0), Vector2(64 + hw, 84), Vector2(64 - hw, 84), Vector2(64 - hw, top + 18.0)])
	var guard: PackedVector2Array = Canvas.rrect(Rect2(34, 82, 60, 13), 5.0)
	var guard_col: Color = _base(id)
	var guard_edge: Color = _dark(id)
	if power:
		guard = Canvas.union(Canvas.rrect(Rect2(30, 82, 68, 13), 5.0), Canvas.union(
			PackedVector2Array([Vector2(30, 86), Vector2(27, 66), Vector2(46, 83)]), PackedVector2Array([Vector2(98, 86), Vector2(101, 66), Vector2(82, 83)])))
		guard_col = GOLD
		guard_edge = GOLD_DARK
	c.fill(_xf(Canvas.rrect(Rect2(58, 94, 12, 22), 4.0), rot, piv), WOOD, 3.4, _dark(id))
	c.fill(_xf(Canvas.circle(Vector2(64, 121), 7.0), rot, piv), guard_col, 3.4, guard_edge)
	c.fill(_xf(blade, rot, piv), Color(0.9, 0.92, 0.97), 3.4, _dark(id))
	c.fill(_xf(guard, rot, piv), guard_col, 3.4, guard_edge)
	if power:
		var badge := Vector2(22, 104)
		c.fill(Canvas.circle(badge, 19.0), Color(1.0, 0.97, 0.9), 3.4, _dark(id))
		c.fill(_up_arrow(badge, 0.55), spiral_col, 2.4, _dark(id))
	return c.finish()

#endregion


#region Helpers
func _base(id: String) -> Color:
	return PAL[id][0]


func _dark(id: String) -> Color:
	return PAL[id][1]


func _light(id: String) -> Color:
	return PAL[id][2]


func _soft(pts: PackedVector2Array, r: float) -> PackedVector2Array:
	var shrunk: Array[PackedVector2Array] = Geometry2D.offset_polygon(pts, -r, Geometry2D.JOIN_MITER)
	if shrunk.is_empty():
		return pts
	return Geometry2D.offset_polygon(shrunk[0], r, Geometry2D.JOIN_ROUND)[0]


func _shrink(pts: PackedVector2Array, d: float) -> PackedVector2Array:
	var out: Array[PackedVector2Array] = Geometry2D.offset_polygon(pts, -d, Geometry2D.JOIN_MITER)
	return out[0] if not out.is_empty() else pts


func _stroke(points: PackedVector2Array, width: float) -> PackedVector2Array:
	var result: PackedVector2Array = Canvas.capsule(points[0], points[1], width)
	for i in range(1, points.size() - 1):
		result = Canvas.union(result, Canvas.capsule(points[i], points[i + 1], width))
	return result


func _z(x: float, y: float, w: float, h: float, t: float) -> PackedVector2Array:
	var k: float = t * 1.3
	return PackedVector2Array([
		Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + t), Vector2(x + k, y + h - t), Vector2(x + w, y + h - t),
		Vector2(x + w, y + h), Vector2(x, y + h), Vector2(x, y + h - t), Vector2(x + w - k, y + t), Vector2(x, y + t)])


func _shield(top_y: float, bottom_y: float, half_w: float) -> PackedVector2Array:
	var mid_y: float = top_y + (bottom_y - top_y) * 0.45
	return _soft(PackedVector2Array([
		Vector2(64 - half_w, top_y + 8), Vector2(64, top_y), Vector2(64 + half_w, top_y + 8), Vector2(64 + half_w, mid_y),
		Vector2(64 + half_w * 0.72, mid_y + (bottom_y - mid_y) * 0.62), Vector2(64, bottom_y),
		Vector2(64 - half_w * 0.72, mid_y + (bottom_y - mid_y) * 0.62), Vector2(64 - half_w, mid_y)]), 5.0)


func _xf(pts: PackedVector2Array, rot: float, pivot: Vector2 = Vector2(64, 64), shift: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var t: Transform2D = Transform2D(0.0, pivot + shift) * Transform2D(rot, Vector2.ZERO) * Transform2D(0.0, -pivot)
	return t * pts


func _mv(pts: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	return Transform2D(0.0, by) * pts


func _up_arrow(at: Vector2, s: float) -> PackedVector2Array:
	var pts := PackedVector2Array([Vector2(0, -26), Vector2(19, -3), Vector2(7.5, -3), Vector2(7.5, 24), Vector2(-7.5, 24), Vector2(-7.5, -3), Vector2(-19, -3)])
	var out := PackedVector2Array()
	for p: Vector2 in pts:
		out.append(at + p * s)
	return _soft(out, 1.5 * s)


func _spiral(centre: Vector2, r: float, turns: float, steps: int = 40) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in steps:
		var k: float = i / float(steps - 1)
		pts.append(centre + Vector2.from_angle(k * TAU * turns) * (r * k))
	return pts
#endregion
