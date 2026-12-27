extends SceneTree
## Builds the placeholder pastry icons: assets/art/pastries/<id>.png, one per data/recipes/*.tres, each readable at about
## 48 px and distinct by shape and colour (bun: golden dome, biscuits: lilac discs with a bat stamp, tart: fluted tin with
## frog eyes, dream cake: a starry layered slice, souffle: a puffed red dome with one eye, custard: a caramel-topped flan with a larva). Drawing helpers:
## icon_canvas.gd.
## Run: $GODOT --headless --path . -s tools/art/build_pastry_icons.gd   (then --import so Godot picks the PNGs up)

const Ownership := preload("res://tools/art/art_ownership.gd")
const Canvas := preload("res://tools/art/icon_canvas.gd")
const ArtPalette := preload("res://tools/art/art_palette.gd")

const OUT_DIR := "res://assets/art/pastries/"

const OUT := Color(0.24, 0.14, 0.09)


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var icons: Dictionary = {
		"plain_bun": _bun(),
		"bat_wing_biscuits": _biscuits(),
		"frog_eye_tart": _tart(),
		"dream_cake": _cake(),
		"substance_souffle": _souffle(),
		"larva_milk_custard": _custard(),
	}
	for id: String in icons:
		var image: Image = icons[id]
		var path: String = OUT_DIR + id + ".png"
		var error: Error = Ownership.new().save_png(image, path)
		print("%s: %s" % [path, "ok" if error == OK else error_string(error)])
	quit()


func _bun() -> Image:
	var c := Canvas.new()
	var dome: PackedVector2Array = Canvas.ellipse(Vector2(64, 70), Vector2(46, 38))
	var upper: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(128, 0), Vector2(128, 80), Vector2(0, 80)])
	var top: PackedVector2Array = Geometry2D.intersect_polygons(dome, upper)[0]
	# Pale underside, then the browned dome.
	c.fill(Canvas.ellipse(Vector2(64, 84), Vector2(46, 15)), Color(0.93, 0.76, 0.46), 3.0)
	c.fill(top, Color(0.86, 0.55, 0.2), 3.0)
	c.fill_clip(Canvas.ellipse(Vector2(84, 96), Vector2(46, 40)), Color(0.72, 0.4, 0.14), top)
	# Three slashes in the crust.
	for x: float in [44.0, 64.0, 84.0]:
		c.fill(Canvas.capsule(Vector2(x - 6, 58), Vector2(x + 6, 46), 5.0), Color(0.98, 0.86, 0.55), 1.5, Color(0.55, 0.3, 0.1))
	# Gloss.
	c.fill_clip(Canvas.ellipse(Vector2(42, 42), Vector2(14, 6), -0.6), Color(1, 0.95, 0.75, 0.8), top)
	return c.finish()


func _bat(c: Object, centre: Vector2, scale: float, col: Color) -> void:
	var right: Array[Vector2] = [
		Vector2(0, -5), Vector2(3, -12), Vector2(5, -6), Vector2(12, -9), Vector2(24, -2), Vector2(19, 2),
		Vector2(15, 0), Vector2(11, 6), Vector2(6, 1), Vector2(0, 8),
	]
	var pts := PackedVector2Array()
	for p: Vector2 in right:
		pts.append(centre + p * scale)
	for i in range(right.size() - 2, 0, -1):
		pts.append(centre + Vector2(-right[i].x, right[i].y) * scale)
	c.fill(pts, col)


func _biscuits() -> Image:
	var c := Canvas.new()
	var dough := Color(0.68, 0.55, 0.72)
	var dark := Color(0.46, 0.34, 0.52)
	var edge := Color(0.22, 0.12, 0.3)
	# Back biscuit.
	c.fill(Canvas.ellipse(Vector2(80, 46), Vector2(34, 30)), dough, 3.0, edge)
	c.fill(Canvas.ellipse(Vector2(80, 46), Vector2(26, 22)), Color(0.74, 0.61, 0.78))
	_bat(c, Vector2(80, 46), 0.9, dark)
	# Front biscuit with a thick bite edge.
	c.fill(Canvas.ellipse(Vector2(54, 82), Vector2(40, 32)), dough, 3.0, edge)
	c.fill_clip(Canvas.ellipse(Vector2(64, 96), Vector2(40, 26)), Color(0.58, 0.45, 0.62), Canvas.ellipse(Vector2(54, 82), Vector2(40, 32)))
	c.fill(Canvas.ellipse(Vector2(54, 80), Vector2(31, 24)), Color(0.76, 0.63, 0.8))
	_bat(c, Vector2(54, 80), 1.15, edge)
	# Sugar crumbs.
	for p: Vector2 in [Vector2(100, 90), Vector2(106, 78), Vector2(14, 56), Vector2(104, 100)]:
		c.fill(Canvas.circle(p, 2.6), Color(0.68, 0.55, 0.72), 1.2, edge)
	return c.finish()


func _eyeball(c: Object, centre: Vector2, r: float) -> void:
	var dark := Color(0.1, 0.25, 0.08)
	c.fill(Canvas.circle(centre, r + 4.0), Color(0.38, 0.72, 0.25), 2.5, dark)
	c.fill(Canvas.circle(centre + Vector2(0, 2), r), Color(0.98, 0.82, 0.18), 2.0, dark)
	c.fill(Canvas.ellipse(centre + Vector2(0, 2), Vector2(r * 0.75, r * 0.3)), Color(0.08, 0.06, 0.06))
	c.fill(Canvas.circle(centre + Vector2(-r * 0.35, -r * 0.15), r * 0.2), Color(1, 1, 1))
	var lid: PackedVector2Array = PackedVector2Array([
		centre + Vector2(-30, -30), centre + Vector2(30, -30), centre + Vector2(30, -r * 0.2),
		centre + Vector2(0, -r * 0.55), centre + Vector2(-30, -r * 0.2),
	])
	c.fill_clip(Canvas.circle(centre, r + 4.0), Color(0.3, 0.6, 0.2), lid)


func _tart() -> Image:
	var c := Canvas.new()
	var crust := Color(0.88, 0.64, 0.32)
	var tin: PackedVector2Array = PackedVector2Array([Vector2(20, 72), Vector2(108, 72), Vector2(96, 108), Vector2(32, 108)])
	c.fill(tin, crust, 3.0)
	c.fill_clip(Canvas.ellipse(Vector2(100, 100), Vector2(50, 40)), Color(0.74, 0.5, 0.22), tin)
	# Fluting.
	for i in 6:
		var x: float = 30.0 + i * 13.0
		var lean: float = (x - 64.0) * 0.18
		c.fill(Canvas.capsule(Vector2(x + lean * 0.3, 80), Vector2(x + lean, 104), 2.6), Color(0.62, 0.4, 0.16))
	c.fill(Canvas.ellipse(Vector2(64, 72), Vector2(44, 16)), Color(0.94, 0.72, 0.38), 3.0)
	c.fill(Canvas.ellipse(Vector2(64, 72), Vector2(36, 11)), Color(0.45, 0.78, 0.3), 2.0, Color(0.2, 0.4, 0.12))
	c.fill(Canvas.ellipse(Vector2(52, 74), Vector2(12, 3), -0.1), Color(0.65, 0.92, 0.5))
	_eyeball(c, Vector2(44, 50), 12.0)
	_eyeball(c, Vector2(84, 46), 12.0)
	return c.finish()


func _cake() -> Image:
	var c := Canvas.new()
	var edge := Color(0.3, 0.16, 0.42)
	var tip := Vector2(14, 62)
	var back := Vector2(112, 46)
	var front := Vector2(98, 82)
	var h: float = 30.0
	var down := Vector2(0, h)
	var cut: PackedVector2Array = PackedVector2Array([tip, front, front + down, tip + down])
	var crust: PackedVector2Array = PackedVector2Array([back, front, front + down, back + down])
	var topf: PackedVector2Array = PackedVector2Array([tip, back, front])
	c.fill(crust, Color(0.5, 0.36, 0.78), 3.0, edge)
	c.fill(cut, Color(0.72, 0.6, 0.96), 3.0, edge)
	# Layers on the cut face: sponge, cream, pink sponge, cream (stripes follow the slanted edge).
	for band: Vector3 in [Vector3(7, 12, 0), Vector3(12, 21, 1), Vector3(21, 25, 0), Vector3(25, 30, 2)]:
		var col: Color = Color(1, 0.96, 0.98)
		if band.z == 1.0:
			col = Color(0.98, 0.62, 0.82)
		elif band.z == 2.0:
			col = Color(0.72, 0.6, 0.96)
		var strip: PackedVector2Array = PackedVector2Array([
			tip + Vector2(0, band.x), front + Vector2(0, band.x), front + Vector2(0, band.y), tip + Vector2(0, band.y),
		])
		c.fill_clip(strip, col, cut)
	c.fill_clip(PackedVector2Array([back, front, front + Vector2(0, 14), back + Vector2(0, 14)]), Color(0.3, 0.1, 0.4, 0.25), crust)
	c.fill(topf, Color(0.9, 0.8, 1.0), 3.0, edge)
	# Frosting drips over the cut edge.
	var frost := Color(0.9, 0.8, 1.0)
	for x: float in [30.0, 56.0, 80.0]:
		var edge_y: float = lerpf(tip.y, front.y, (x - tip.x) / (front.x - tip.x))
		c.fill_clip(Canvas.capsule(Vector2(x, edge_y), Vector2(x, edge_y + 9.0 + (x - 30.0) * 0.06), 8.0), frost, cut)
	c.fill(Canvas.capsule(tip, front, 3.0), frost)
	# A star and sprinkles on top.
	c.fill(Canvas.star(Vector2(74, 62), 12, 5.2), Color(1, 0.9, 0.35), 2.0, Color(0.7, 0.45, 0.1))
	c.fill(Canvas.circle(Vector2(46, 64), 2.4), Color(0.98, 0.62, 0.82))
	c.fill(Canvas.circle(Vector2(98, 66), 2.4), Color(0.6, 0.9, 1.0))
	c.fill(Canvas.star(Vector2(106, 22), 10, 2.6, 4), Color(1, 0.95, 0.6), 1.5, Color(0.7, 0.45, 0.1))
	c.fill(Canvas.star(Vector2(24, 34), 7, 2, 4), Color(1, 0.95, 0.6), 1.2, Color(0.7, 0.45, 0.1))
	return c.finish()


func _souffle() -> Image:
	var c := Canvas.new()
	# The Substance's own reds (build_ingredient_icons.gd).
	var palette := ArtPalette.new()
	var goo: Color = palette.named("Parasite red shadow")
	var goo_out: Color = palette.named("Parasite red dark")
	var goo_light: Color = palette.named("Parasite red base")
	var goo_shine: Color = palette.named("Parasite red light")
	var dish_out: Color = palette.named("Neutral dark")
	# Puffed top with three lobes, taller than the dish.
	var puff: PackedVector2Array = Canvas.ellipse(Vector2(64, 56), Vector2(40, 30))
	puff = Canvas.union(puff, Canvas.ellipse(Vector2(36, 66), Vector2(20, 18)))
	puff = Canvas.union(puff, Canvas.ellipse(Vector2(92, 66), Vector2(20, 18)))
	puff = Canvas.union(puff, Canvas.ellipse(Vector2(64, 44), Vector2(26, 22)))
	c.fill(puff, goo, 3.0, goo_out)
	c.fill_clip(Canvas.ellipse(Vector2(86, 84), Vector2(48, 38)), goo_light, puff)
	c.fill_clip(Canvas.ellipse(Vector2(42, 38), Vector2(13, 6), -0.6), goo_shine, puff)
	c.fill(Canvas.circle(Vector2(28, 54), 2.6), goo_shine)
	# The dish: a white ramekin with ridges, in front of the puff.
	var dish: PackedVector2Array = PackedVector2Array([Vector2(26, 76), Vector2(102, 76), Vector2(94, 112), Vector2(34, 112)])
	c.fill(dish, palette.named("Witch white base"), 3.0, dish_out)
	c.fill_clip(Canvas.ellipse(Vector2(104, 108), Vector2(46, 36)), palette.named("Witch white shadow"), dish)
	for i in 7:
		var x: float = 34.0 + i * 10.0
		c.fill(Canvas.capsule(Vector2(x + (x - 64.0) * 0.03, 84), Vector2(x + (x - 64.0) * 0.1, 108), 2.4), palette.named("Witch white dark"))
	c.fill(Canvas.rrect(Rect2(22, 70, 84, 11), 5.0), palette.named("Witch white light"), 3.0, dish_out)
	# One eye in the souffle.
	var eye_c := Vector2(64, 52)
	var eye: PackedVector2Array = Canvas.ellipse(eye_c, Vector2(15, 13))
	c.fill(eye, palette.named("Witch white base"), 2.5, goo_out)
	c.fill_clip(Canvas.circle(eye_c + Vector2(2, 1), 8.5), palette.named("Moonlight yellow base"), eye)
	c.fill_clip(Canvas.ellipse(eye_c + Vector2(2, 1), Vector2(4, 6)), palette.named("Neutral dark"), eye)
	c.fill_clip(Canvas.circle(eye_c + Vector2(0, -2), 1.8), palette.named("Witch white light"), eye)
	# Steam curls.
	for x: float in [48.0, 80.0]:
		c.fill(Canvas.star(Vector2(x, 14), 6, 2, 4), palette.named("Witch purple light"), 1.0, palette.named("Witch purple shadow"))
	return c.finish()


func _custard() -> Image:
	var c := Canvas.new()
	var edge := Color(0.36, 0.2, 0.08)
	# The plate.
	c.fill(Canvas.ellipse(Vector2(64, 100), Vector2(54, 14)), Color(0.82, 0.86, 0.92), 3.0, Color(0.28, 0.3, 0.4))
	c.fill(Canvas.ellipse(Vector2(64, 98), Vector2(44, 9)), Color(0.94, 0.96, 1.0))
	# The flan: narrow top, wide round foot.
	var body: PackedVector2Array = PackedVector2Array([Vector2(36, 50), Vector2(92, 50), Vector2(104, 92), Vector2(24, 92)])
	body = Canvas.union(body, Canvas.ellipse(Vector2(64, 92), Vector2(40, 10)))
	c.fill(body, Color(1.0, 0.9, 0.58), 3.0, edge)
	c.fill_clip(Canvas.ellipse(Vector2(104, 92), Vector2(34, 42)), Color(0.93, 0.76, 0.4), body)
	# Caramel on top, running down the side.
	var caramel := Color(0.72, 0.36, 0.1)
	for drip: Vector2 in [Vector2(42, 68), Vector2(62, 76), Vector2(82, 66)]:
		c.fill_clip(Canvas.capsule(Vector2(drip.x, 48), drip, 10.0), caramel, body)
	c.fill(Canvas.ellipse(Vector2(64, 50), Vector2(29, 10)), caramel, 3.0, edge)
	c.fill(Canvas.ellipse(Vector2(52, 48), Vector2(10, 2.6), -0.1), Color(0.95, 0.66, 0.3))
	# A plump larva curled on top.
	var grub := Color(0.98, 0.95, 0.84)
	var grub_edge := Color(0.42, 0.34, 0.24)
	for p: Vector3 in [Vector3(46, 40, 8), Vector3(56, 34, 10), Vector3(68, 32, 11), Vector3(81, 35, 12)]:
		c.fill(Canvas.circle(Vector2(p.x, p.y), p.z), grub, 2.5, grub_edge)
	c.fill(Canvas.circle(Vector2(79, 33), 2.2), Color(0.1, 0.06, 0.06))
	c.fill(Canvas.circle(Vector2(87, 33), 2.2), Color(0.1, 0.06, 0.06))
	c.fill(Canvas.ellipse(Vector2(83, 39), Vector2(3, 1.3)), Color(0.9, 0.5, 0.5))
	return c.finish()
