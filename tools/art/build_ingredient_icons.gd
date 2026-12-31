extends SceneTree
## Builds the placeholder ingredient icons: assets/art/ingredients/<id>.png, one per data/ingredients/*.tres, each
## readable at about 48 px and distinct by shape and colour. Substance is the parasite goo: a glossy red blob with
## ONE eye, also drawn as animation frames in assets/art/ingredients/substance/ (open, look_left, look_right, look_up,
## half, closed); substance.png is the still (eye open). Drawing helpers: icon_canvas.gd.
## Run: $GODOT --headless --path . -s tools/art/build_ingredient_icons.gd   (then --import so Godot picks the PNGs up)

const Ownership := preload("res://tools/art/art_ownership.gd")
const Canvas := preload("res://tools/art/icon_canvas.gd")
const ArtPalette := preload("res://tools/art/art_palette.gd")

const OUT_DIR := "res://assets/art/ingredients/"
const FRAME_DIR := "res://assets/art/ingredients/substance/"

const OUT := Color(0.24, 0.14, 0.09)


## substance frame name -> [pupil offset, lid closed fraction 0..1, wobble phase].
const FRAMES := {
	"open": [Vector2(0, 0), 0.0, 0.0],
	"look_left": [Vector2(-6, 1), 0.0, 0.0],
	"look_right": [Vector2(6, 1), 0.0, 0.0],
	"look_up": [Vector2(0, -5), 0.0, 0.0],
	"half": [Vector2(0, 1), 0.5, 0.0],
	"closed": [Vector2(0, 0), 1.0, 0.0],
}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FRAME_DIR))
	var icons: Dictionary = {
		"ghostwheat": _ghostwheat(),
		"cobweb_sugar": _cobweb_sugar(),
		"larva_milk": _larva_milk(),
		"deep_cave_bat_wings": _bat_wings(),
		"toad_eyes": _toad_eyes(),
		"glowing_mushroom": _mushroom(),
		"cursed_wisps": _cursed_wisps(),
	}
	for id: String in icons:
		_save(icons[id], OUT_DIR + id + ".png")
	for frame: String in FRAMES:
		var spec: Array = FRAMES[frame]
		var image: Image = _substance(spec[0], spec[1], spec[2])
		_save(image, FRAME_DIR + frame + ".png")
		if frame == "open":
			_save(image, OUT_DIR + "substance.png")
	quit()


func _save(image: Image, path: String) -> void:
	var error: Error = Ownership.new().save_png(image, path)
	print("%s: %s" % [path, "ok" if error == OK else error_string(error)])


func _ghostwheat() -> Image:
	var c := Canvas.new()
	var belly: PackedVector2Array = Canvas.ellipse(Vector2(64, 82), Vector2(46, 32))
	var neck: PackedVector2Array = PackedVector2Array([Vector2(48, 36), Vector2(80, 36), Vector2(94, 66), Vector2(34, 66)])
	var sack: PackedVector2Array = Canvas.union(belly, neck)
	# Flared, ruffled mouth above the rope.
	var mouth: PackedVector2Array = PackedVector2Array([Vector2(32, 14), Vector2(96, 14), Vector2(82, 40), Vector2(46, 40)])
	c.fill(mouth, Color(0.9, 0.82, 0.64), 3.0)
	for x: float in [44.0, 56.0, 68.0, 80.0]:
		c.fill(Canvas.capsule(Vector2(x, 16), Vector2(x + (x - 62.0) * 0.1, 34), 2.0), Color(0.74, 0.64, 0.46))
	c.fill(sack, Color(0.96, 0.91, 0.78), 3.0)
	c.fill_clip(Canvas.ellipse(Vector2(92, 92), Vector2(34, 34)), Color(0.85, 0.77, 0.6), sack)
	c.fill(Canvas.rrect(Rect2(40, 34, 48, 8), 3.0), Color(0.62, 0.38, 0.2), 2.0)
	# Label patch with a wheat ear.
	c.fill(Canvas.rrect(Rect2(40, 66, 48, 34), 6.0), Color(0.98, 0.96, 0.9), 2.0, Color(0.55, 0.4, 0.28))
	c.fill(Canvas.capsule(Vector2(64, 96), Vector2(64, 70), 2.4), Color(0.7, 0.5, 0.2))
	for i in 3:
		var y: float = 76.0 + i * 6.5
		c.fill(Canvas.ellipse(Vector2(58, y), Vector2(5.5, 2.6), -0.6), Color(0.88, 0.66, 0.22))
		c.fill(Canvas.ellipse(Vector2(70, y), Vector2(5.5, 2.6), 0.6), Color(0.88, 0.66, 0.22))
	# Flour puffs.
	for p: Vector3 in [Vector3(20, 60, 9), Vector3(12, 76, 6), Vector3(110, 56, 7), Vector3(116, 70, 4)]:
		c.fill(Canvas.circle(Vector2(p.x, p.y), p.z), Color(1, 1, 1, 0.9), 1.5, Color(0.7, 0.62, 0.5, 0.8))
	return c.finish()


func _cobweb_sugar() -> Image:
	var c := Canvas.new()
	var top := Color(1.0, 1.0, 1.0)
	var left := Color(0.78, 0.86, 0.96)
	var right := Color(0.6, 0.72, 0.88)
	var edge := Color(0.28, 0.36, 0.55)
	for centre: Vector2 in [Vector2(64, 46), Vector2(38, 74), Vector2(88, 74)]:
		var faces: Array[PackedVector2Array] = Canvas.iso_box(centre, 24.0, 12.0, 27.0)
		c.fill(faces[1], left, 2.2, edge)
		c.fill(faces[2], right, 2.2, edge)
		c.fill(faces[0], top, 2.2, edge)
		# Crystal glints on the top faces.
		c.fill(Canvas.circle(centre + Vector2(-6, -2), 1.8), Color(0.75, 0.85, 1.0))
		c.fill(Canvas.circle(centre + Vector2(7, 2), 1.5), Color(0.75, 0.85, 1.0))
	# Sparkles.
	c.fill(Canvas.star(Vector2(106, 28), 11, 3, 4), Color(1, 0.97, 0.6), 1.5, Color(0.8, 0.6, 0.2))
	c.fill(Canvas.star(Vector2(20, 40), 7, 2, 4), Color(1, 0.97, 0.6), 1.2, Color(0.8, 0.6, 0.2))
	return c.finish()


func _larva_milk() -> Image:
	var c := Canvas.new()
	var faces: Array[PackedVector2Array] = Canvas.iso_box(Vector2(60, 54), 42.0, 20.0, 34.0)
	c.fill(faces[1], Color(0.97, 0.8, 0.22), 3.0)
	c.fill(faces[2], Color(0.86, 0.64, 0.12), 3.0)
	c.fill(faces[0], Color(1.0, 0.94, 0.58), 3.0)
	# A cut-off slice on the top face and a melted gloss.
	var cut: PackedVector2Array = PackedVector2Array([Vector2(38, 52), Vector2(60, 41), Vector2(84, 53), Vector2(62, 64)])
	c.fill(Canvas.capsule(Vector2(40, 60), Vector2(84, 60), 2.5), Color(0.9, 0.76, 0.3))
	c.fill_clip(Canvas.capsule(Vector2(42, 46), Vector2(80, 66), 2.2), Color(0.92, 0.78, 0.3), faces[0])
	c.fill_clip(Canvas.capsule(Vector2(52, 41), Vector2(88, 62), 2.2), Color(0.92, 0.78, 0.3), faces[0])
	c.fill(Canvas.ellipse(Vector2(28, 76), Vector2(3.5, 9), 0.0), Color(1, 1, 0.85, 0.7))
	# Foil wrapper corner on the right face.
	var foil: PackedVector2Array = PackedVector2Array([Vector2(60, 74), Vector2(102, 54), Vector2(102, 70), Vector2(60, 92)])
	c.fill_clip(foil, Color(0.8, 0.86, 0.92), faces[2])
	c.fill_clip(Canvas.capsule(Vector2(60, 74), Vector2(102, 54), 2.0), Color(0.55, 0.62, 0.72), faces[2])
	# a drop of melted butter
	c.fill(Canvas.ellipse(Vector2(100, 96), Vector2(5, 7)), Color(1.0, 0.88, 0.3), 2.0)
	if cut.size() == 0:
		pass
	return c.finish()


func _bat_wings() -> Image:
	var c := Canvas.new()
	var membrane := Color(0.5, 0.4, 0.7)
	var bone := Color(0.17, 0.09, 0.27)
	var shoulder := Vector2(14, 108)
	var elbow := Vector2(14, 56)
	var wrist := Vector2(40, 22)
	var tips: Array[Vector2] = [Vector2(120, 30), Vector2(116, 64), Vector2(98, 94), Vector2(66, 112)]
	# Membrane with scalloped trailing edge between the finger tips.
	var wing: PackedVector2Array = PackedVector2Array([
		shoulder, elbow, wrist, tips[0], Vector2(100, 50), tips[1], Vector2(94, 78), tips[2], Vector2(72, 98), tips[3],
		Vector2(40, 96),
	])
	c.fill(wing, membrane, 3.0, bone)
	c.fill_clip(Canvas.ellipse(Vector2(86, 40), Vector2(40, 12), 0.25), Color(0.66, 0.55, 0.86), wing)
	c.fill_clip(Canvas.ellipse(Vector2(30, 104), Vector2(60, 30)), Color(0.4, 0.3, 0.6), wing)
	for tip: Vector2 in tips:
		c.fill(Canvas.capsule(wrist, tip, 4.2), bone)
	c.fill(Canvas.capsule(shoulder, elbow, 6.0), bone)
	c.fill(Canvas.capsule(elbow, wrist, 6.0), bone)
	c.fill(Canvas.circle(wrist, 6.0), bone)
	# Thumb claw.
	c.fill(PackedVector2Array([Vector2(34, 24), Vector2(34, 6), Vector2(46, 20)]), Color(0.95, 0.9, 0.82), 2.0, bone)
	return c.finish()


func _toad_eyes() -> Image:
	var c := Canvas.new()
	for centre: Vector2 in [Vector2(36, 66), Vector2(92, 62)]:
		c.fill(Canvas.ellipse(centre, Vector2(28, 26)), Color(0.38, 0.72, 0.25), 3.0, Color(0.1, 0.25, 0.08))
		var ball: PackedVector2Array = Canvas.ellipse(centre + Vector2(0, 3), Vector2(19, 18))
		c.fill(ball, Color(0.98, 0.82, 0.18), 2.5, Color(0.1, 0.25, 0.08))
		c.fill(Canvas.ellipse(centre + Vector2(0, 3), Vector2(15, 5.5)), Color(0.08, 0.06, 0.06))
		c.fill(Canvas.circle(centre + Vector2(-6, -4), 3.2), Color(1, 1, 1))
		# Heavy lid over the top of the eye.
		var lid: PackedVector2Array = PackedVector2Array([
			centre + Vector2(-30, -30), centre + Vector2(30, -30), centre + Vector2(30, -2),
			centre + Vector2(14, -9), centre + Vector2(0, -10), centre + Vector2(-14, -9), centre + Vector2(-30, -2),
		])
		c.fill_clip(Canvas.ellipse(centre, Vector2(28, 26)), Color(0.3, 0.6, 0.2), lid)
		c.fill(Canvas.capsule(centre + Vector2(-18, -9), centre + Vector2(18, -9), 2.5), Color(0.1, 0.25, 0.08))
	return c.finish()


func _mushroom() -> Image:
	var c := Canvas.new()
	var dark := Color(0.04, 0.28, 0.3)
	for r: float in [58.0, 48.0]:
		c.fill(Canvas.circle(Vector2(64, 64), r), Color(0.3, 1.0, 0.9, 0.1))
	# Small side mushroom.
	c.fill(Canvas.rrect(Rect2(90, 78, 10, 28), 4.0), Color(0.9, 0.97, 0.9), 2.0, dark)
	var cap2: PackedVector2Array = Canvas.ellipse(Vector2(95, 82), Vector2(17, 14))
	var cut2: PackedVector2Array = PackedVector2Array([Vector2(60, 40), Vector2(130, 40), Vector2(130, 82), Vector2(60, 82)])
	c.fill(Geometry2D.intersect_polygons(cap2, cut2)[0], Color(0.3, 0.88, 0.82), 2.2, dark)
	# Stem.
	var stem: PackedVector2Array = PackedVector2Array([
		Vector2(52, 54), Vector2(76, 54), Vector2(78, 98), Vector2(86, 112), Vector2(42, 112), Vector2(50, 98),
	])
	c.fill(stem, Color(0.93, 0.99, 0.93), 3.0, dark)
	c.fill_clip(Canvas.ellipse(Vector2(86, 80), Vector2(16, 42)), Color(0.72, 0.88, 0.82), stem)
	# Cap: a dome, gills as a thin dark underside.
	var cap: PackedVector2Array = Canvas.ellipse(Vector2(64, 58), Vector2(48, 40))
	var upper: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(128, 0), Vector2(128, 58), Vector2(0, 58)])
	var cap_dome: PackedVector2Array = Geometry2D.intersect_polygons(cap, upper)[0]
	c.fill(cap_dome, Color(0.22, 0.9, 0.84), 3.0, dark)
	c.fill_clip(Canvas.ellipse(Vector2(92, 66), Vector2(44, 42)), Color(0.12, 0.7, 0.7), cap_dome)
	c.fill_clip(Canvas.ellipse(Vector2(44, 34), Vector2(18, 8), -0.5), Color(0.7, 1.0, 0.96), cap_dome)
	c.fill_clip(PackedVector2Array([Vector2(0, 52), Vector2(128, 52), Vector2(128, 58), Vector2(0, 58)]), Color(0.06, 0.4, 0.42), cap_dome)
	for p: Vector3 in [Vector3(42, 44, 6), Vector3(68, 28, 5), Vector3(84, 42, 7), Vector3(62, 46, 4)]:
		c.fill(Canvas.circle(Vector2(p.x, p.y), p.z), Color(0.92, 1.0, 0.97))
	# Glow motes.
	c.fill(Canvas.star(Vector2(114, 24), 8, 2.5, 4), Color(0.8, 1, 0.95), 1.0, dark)
	c.fill(Canvas.star(Vector2(14, 36), 6, 2, 4), Color(0.8, 1, 0.95), 1.0, dark)
	return c.finish()


func _cursed_wisps() -> Image:
	var c := Canvas.new()
	var glass_out := Color(0.25, 0.2, 0.45)
	var body: PackedVector2Array = Canvas.circle(Vector2(64, 82), 34.0)
	var neck: PackedVector2Array = Canvas.rrect(Rect2(52, 30, 24, 40), 3.0)
	var flask: PackedVector2Array = Canvas.union(body, neck)
	# Cork.
	c.fill(Canvas.rrect(Rect2(50, 14, 28, 20), 4.0), Color(0.75, 0.55, 0.32), 2.5, OUT)
	c.fill(flask, Color(0.88, 0.9, 1.0, 1.0), 3.0, glass_out)
	# Liquid.
	var liquid: PackedVector2Array = PackedVector2Array()
	liquid.append(Vector2(20, 120))
	liquid.append(Vector2(20, 72))
	for i in 25:
		var x: float = 20.0 + i * 3.5
		liquid.append(Vector2(x, 72.0 + sin(i * 0.9) * 3.0))
	liquid.append(Vector2(108, 120))
	c.fill_clip(liquid, Color(0.72, 0.52, 1.0), flask)
	c.fill_clip(Canvas.ellipse(Vector2(82, 100), Vector2(30, 26)), Color(0.58, 0.38, 0.92), flask)
	# Wisp inside.
	c.fill(Canvas.ellipse(Vector2(60, 90), Vector2(6, 11), 0.3), Color(1, 0.95, 1, 0.85))
	c.fill(Canvas.circle(Vector2(70, 100), 3), Color(1, 0.95, 1, 0.85))
	# Glass shine.
	c.fill(Canvas.capsule(Vector2(40, 74), Vector2(42, 94), 5), Color(1, 1, 1, 0.8))
	# Sparkles around.
	c.fill(Canvas.star(Vector2(106, 40), 11, 3, 4), Color(0.9, 0.8, 1), 1.5, Color(0.45, 0.25, 0.8))
	c.fill(Canvas.star(Vector2(20, 54), 8, 2.5, 4), Color(0.9, 0.8, 1), 1.2, Color(0.45, 0.25, 0.8))
	return c.finish()


## One frame of the substance blob: `pupil` offsets the pupil, `lid` is the closed fraction (0 open, 1 shut),
## `phase` shifts the outline's wobble.
func _substance(pupil: Vector2, lid: float, phase: float) -> Image:
	# Red is the parasite's colour.
	var palette := ArtPalette.new()
	var goo_out: Color = palette.named("Parasite red dark")
	var goo: Color = palette.named("Parasite red shadow")
	var goo_light: Color = palette.named("Parasite red base")
	var goo_shine: Color = palette.named("Parasite red light")
	var eye_white: Color = palette.named("Witch white base")
	var eye_iris: Color = palette.named("Moonlight yellow base")
	var pupil_colour: Color = palette.named("Neutral dark")
	var glint: Color = palette.named("Witch white light")
	var c := Canvas.new()
	var centre := Vector2(64, 68)
	var pts := PackedVector2Array()
	for i in 120:
		var a: float = TAU * i / 120.0
		var r: float = 40.0 + 3.0 * sin(3.0 * a + phase + 0.7) + 2.0 * sin(5.0 * a - phase * 1.4 + 1.9)
		# Flatter, wider at the bottom like a slumped blob.
		var p := Vector2(cos(a) * r * 1.12, sin(a) * r * 0.86)
		if p.y > 0.0:
			p.x *= 1.0 + 0.12 * (p.y / 34.0)
		pts.append(centre + p)
	var drips: Array[PackedVector2Array] = [
		Canvas.capsule(Vector2(40, 90), Vector2(40, 108 + sin(phase) * 2.0), 10.0),
		Canvas.capsule(Vector2(86, 92), Vector2(86, 104 - cos(phase) * 2.0), 8.0),
		Canvas.circle(Vector2(104, 112), 4.0),
	]
	var body: PackedVector2Array = pts
	for d: PackedVector2Array in drips.slice(0, 2):
		body = Canvas.union(body, d)
	c.fill(body, goo, 3.0, goo_out)
	c.fill(drips[2], goo, 2.0, goo_out)
	# Lower belly lighter, upper left shine.
	c.fill_clip(Canvas.ellipse(centre + Vector2(6, 26), Vector2(44, 22)), goo_light, body)
	c.fill_clip(Canvas.ellipse(Vector2(34, 42), Vector2(15, 8), -0.7), goo_shine, body)
	c.fill(Canvas.circle(Vector2(26, 56), 3.2), goo_shine)
	c.fill_clip(Canvas.ellipse(Vector2(98, 56), Vector2(4, 9), 0.5), goo_light, body)
	# The one eye.
	var eye_c := Vector2(66, 64)
	var eye_r := Vector2(24, 20)
	var eye: PackedVector2Array = Canvas.ellipse(eye_c, eye_r)
	c.fill(eye, eye_white, 3.0, goo_out)
	var iris_c: Vector2 = eye_c + pupil
	c.fill_clip(Canvas.circle(iris_c, 12.5), eye_iris, eye)
	c.fill_clip(Canvas.ellipse(iris_c, Vector2(6, 8.5)), pupil_colour, eye)
	c.fill_clip(Canvas.circle(iris_c + Vector2(-3, -4), 2.6), glint, eye)
	if lid > 0.0:
		var closed: bool = lid >= 1.0
		var edge_y: float = eye_c.y - eye_r.y + lid * (eye_r.y * 2.0 + 2.0)
		if closed:
			edge_y = eye_c.y + 2.0
		var curve: float = 5.0 * (1.0 - 0.4 * lid)
		var lid_poly := PackedVector2Array([Vector2(eye_c.x - 40, eye_c.y - 40), Vector2(eye_c.x + 40, eye_c.y - 40)])
		for i in 21:
			var u: float = 1.0 - i / 10.0
			lid_poly.append(Vector2(eye_c.x + u * 40.0, edge_y + curve * (1.0 - u * u)))
		if closed:
			c.fill(eye, goo_light)
		else:
			c.fill_clip(lid_poly, goo_light, eye)
		# Lid edge line (the closed eye ends up as a dark smiling slit with lashes).
		var line_pts := PackedVector2Array()
		for i in 21:
			var u: float = -1.0 + i / 10.0
			line_pts.append(Vector2(eye_c.x + u * eye_r.x * 0.95, edge_y + curve * (1.0 - u * u)))
		for band: PackedVector2Array in Canvas.polyline_band(line_pts, 3.0):
			c.fill_clip(band, goo_out, eye)
		if closed:
			for u: float in [-0.8, -0.4, 0.0, 0.4, 0.8]:
				var base := Vector2(eye_c.x + u * eye_r.x, edge_y + curve * (1.0 - u * u))
				c.fill(Canvas.capsule(base, base + Vector2(u * 4.0, 5.0), 2.2), goo_out)
	return c.finish()
