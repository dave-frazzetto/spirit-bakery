extends SceneTree
## Builds the placeholder art of the cosmetic spirit-dungeon props: data/dungeon/props/art/<id>.png, one per
## data/dungeon/props/<id>.tres. Each prop is drawn on a 128 unit canvas (feet at the bottom), cropped to what is
## drawn and scaled to its height in metres (100 px per metre, as the billboards read it). Drawing helpers: icon_canvas.gd.
## Replace a PNG with final art, no code change needed.
## Run: $GODOT --headless --path . -s tools/art/build_prop_art.gd   (then --import so Godot picks the PNGs up)

const Canvas := preload("res://tools/art/icon_canvas.gd")
const OUT_DIR := "res://data/dungeon/props/art/"

const INK := Color(0.09, 0.05, 0.14)
const STONE := Color(0.55, 0.55, 0.62)
const STONE_DARK := Color(0.38, 0.38, 0.47)
const STONE_LIGHT := Color(0.72, 0.72, 0.8)
const WOOD := Color(0.42, 0.27, 0.2)
const WOOD_DARK := Color(0.28, 0.17, 0.14)
const WAX := Color(0.93, 0.9, 0.84)
const SPIRIT := Color(0.55, 0.95, 0.95)
const SPIRIT_DEEP := Color(0.25, 0.7, 0.85)
const SPIRIT_CORE := Color(0.92, 1.0, 1.0)
const VIOLET := Color(0.62, 0.45, 0.85)
const RED := Color(0.78, 0.2, 0.24)
const RED_DARK := Color(0.5, 0.1, 0.16)
const PAPER := Color(0.98, 0.9, 0.7)
const MOSS := Color(0.3, 0.5, 0.35)
const BONE := Color(0.92, 0.88, 0.8)

## id -> height in metres.
const HEIGHTS := {
	"spirit_candles": 0.6, "paper_lantern": 1.3, "stone_lantern": 1.15, "offering_bowl": 0.45,
	"jizo_statue": 1.0, "fox_statue": 0.95, "soul_flames": 0.85, "charm_stake": 1.1, "grave_marker": 0.95,
	"bone_pile": 0.4, "glow_mushrooms": 0.5, "wind_chime": 1.25, "spirit_mirror": 1.3, "torii_fragment": 1.7,
}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	for id: String in HEIGHTS:
		var canvas := Canvas.new(128, 4)
		call("_draw_" + id, canvas)
		var image: Image = canvas.finish()
		# Scale by the solid part (so the prop is as tall as its height says) and keep the faint glow around it; the
		# picture ends at the solid bottom, so the feet are on the ground.
		var solid: Rect2i = _solid_rect(image)
		var used: Rect2i = image.get_used_rect()
		var region := Rect2i(used.position, Vector2i(used.size.x, solid.end.y - used.position.y))
		image = image.get_region(region)
		var height_px: int = roundi(float(HEIGHTS[id]) * 100.0)
		var factor: float = float(height_px) / float(solid.size.y)
		image.resize(maxi(8, roundi(region.size.x * factor)), maxi(8, roundi(region.size.y * factor)), Image.INTERPOLATE_LANCZOS)
		var width_px: int = image.get_width()
		var path: String = OUT_DIR + id + ".png"
		var error: Error = image.save_png(path)
		print("%s: %s (%d px wide, %d px tall)" % [path, "ok" if error == OK else error_string(error), width_px, image.get_height()])
	quit()


## The bounds of the pixels that are mostly opaque (the glows are fainter).
static func _solid_rect(image: Image) -> Rect2i:
	var low := Vector2i(image.get_width(), image.get_height())
	var high := Vector2i(-1, -1)
	for y: int in image.get_height():
		for x: int in image.get_width():
			if image.get_pixel(x, y).a > 0.6:
				low = Vector2i(mini(low.x, x), mini(low.y, y))
				high = Vector2i(maxi(high.x, x), maxi(high.y, y))
	return Rect2i(low, high - low + Vector2i.ONE)


static func _rect(x: float, y: float, w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)])


static func _poly(points: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Variant in points:
		out.append(p as Vector2)
	return out


## A soft glow: translucent discs, the biggest first.
static func _glow(c: Canvas, at: Vector2, radius: float, col: Color) -> void:
	for k: int in 4:
		var f: float = 1.0 - float(k) * 0.24
		c.fill(Canvas.circle(at, radius * f), Color(col.r, col.g, col.b, 0.13))


## A teardrop flame with its tip up: base centre, height, width.
static func _flame(c: Canvas, base: Vector2, h: float, w: float, col: Color, core: Color) -> void:
	var pts := _poly([base + Vector2(-w * 0.5, 0), base + Vector2(-w * 0.55, -h * 0.35), base + Vector2(-w * 0.2, -h * 0.7),
			base + Vector2(0, -h), base + Vector2(w * 0.25, -h * 0.65), base + Vector2(w * 0.55, -h * 0.35),
			base + Vector2(w * 0.5, 0)])
	c.fill(pts, col, 1.5, INK)
	c.fill(Canvas.ellipse(base + Vector2(0, -h * 0.28), Vector2(w * 0.24, h * 0.2)), core)


static func _shadow(c: Canvas, at: Vector2, rx: float) -> void:
	c.fill(Canvas.ellipse(at, Vector2(rx, rx * 0.22)), Color(0.0, 0.0, 0.0, 0.28))


static func _draw_spirit_candles(c: Canvas) -> void:
	_shadow(c, Vector2(64, 118), 40)
	for spec: Array in [[40.0, 60.0, 18.0], [64.0, 38.0, 22.0], [88.0, 70.0, 16.0]]:
		var x: float = spec[0]
		var top: float = spec[1]
		var w: float = spec[2]
		_glow(c, Vector2(x, top - 8), 22, SPIRIT)
		c.fill(_rect(x - w * 0.5, top, w, 116 - top), WAX, 2.0, INK)
		c.fill(_poly([Vector2(x - w * 0.5, top + 4), Vector2(x - w * 0.15, top + 18), Vector2(x + w * 0.1, top + 6),
				Vector2(x + w * 0.5, top + 12), Vector2(x + w * 0.5, top)]), Color(0.8, 0.95, 0.97), 0.0)
		_flame(c, Vector2(x, top - 2), 22, 10, SPIRIT, SPIRIT_CORE)


static func _draw_paper_lantern(c: Canvas) -> void:
	_shadow(c, Vector2(64, 120), 24)
	c.fill(_rect(60, 56, 8, 62), WOOD, 2.0, INK)
	c.fill(_rect(46, 112, 36, 8), WOOD_DARK, 2.0, INK)
	c.fill(_rect(40, 14, 48, 8), WOOD_DARK, 2.0, INK)
	_glow(c, Vector2(64, 44), 34, Color(1.0, 0.75, 0.4))
	c.fill(Canvas.ellipse(Vector2(64, 40), Vector2(26, 22)), Color(1.0, 0.7, 0.45), 2.5, INK)
	c.fill(Canvas.ellipse(Vector2(64, 40), Vector2(16, 18)), Color(1.0, 0.9, 0.6))
	for dx: float in [-14.0, 0.0, 14.0]:
		c.fill(_rect(64 + dx - 1, 20, 2, 40), Color(0.62, 0.3, 0.2, 0.7))
	c.fill(_rect(50, 60, 28, 6), WOOD_DARK, 2.0, INK)


static func _draw_stone_lantern(c: Canvas) -> void:
	_shadow(c, Vector2(64, 120), 34)
	c.fill(_rect(34, 106, 60, 14), STONE_DARK, 2.5, INK)
	c.fill(_rect(52, 66, 24, 42), STONE, 2.5, INK)
	c.fill(_rect(40, 52, 48, 14), STONE_LIGHT, 2.5, INK)
	_glow(c, Vector2(64, 42), 30, Color(1.0, 0.8, 0.45))
	c.fill(_rect(46, 26, 36, 26), STONE, 2.5, INK)
	c.fill(_rect(54, 31, 20, 16), Color(1.0, 0.88, 0.5))
	c.fill(_poly([Vector2(30, 28), Vector2(98, 28), Vector2(82, 10), Vector2(46, 10)]), STONE_DARK, 2.5, INK)
	c.fill(Canvas.circle(Vector2(64, 6), 5.0), STONE_LIGHT, 2.0, INK)


static func _draw_offering_bowl(c: Canvas) -> void:
	_shadow(c, Vector2(64, 118), 40)
	c.fill(_rect(62, 26, 3, 52), WOOD, 1.5, INK)
	_glow(c, Vector2(63, 24), 14, Color(1.0, 0.55, 0.3))
	c.fill(Canvas.circle(Vector2(63, 24), 3.5), Color(1.0, 0.5, 0.25))
	for k: int in 4:
		var pts: Array[Vector2] = []
		for t: int in 6:
			pts.append(Vector2(63 + sin(t * 1.4 + k) * 6.0, 18 - t * 3.0))
		for band: PackedVector2Array in Canvas.polyline_band(PackedVector2Array(pts), 2.2):
			c.fill(band, Color(0.85, 0.85, 0.95, 0.35))
	c.fill(Canvas.ellipse(Vector2(64, 82), Vector2(24, 15)), PAPER, 2.0, INK)
	c.fill(_poly([Vector2(16, 82), Vector2(112, 82), Vector2(98, 112), Vector2(30, 112)]), VIOLET, 3.0, INK)
	c.fill(_rect(18, 84, 92, 6), Color(0.85, 0.7, 1.0, 0.6))
	c.fill(_rect(38, 112, 52, 6), WOOD_DARK, 2.0, INK)


static func _draw_jizo_statue(c: Canvas) -> void:
	_shadow(c, Vector2(64, 120), 30)
	c.fill(_rect(36, 106, 56, 14), STONE_DARK, 2.5, INK)
	c.fill(_poly([Vector2(42, 106), Vector2(86, 106), Vector2(80, 60), Vector2(48, 60)]), STONE, 2.5, INK)
	c.fill(_poly([Vector2(52, 62), Vector2(76, 62), Vector2(72, 76), Vector2(64, 82), Vector2(56, 76)]), RED, 2.0, INK)
	c.fill(Canvas.circle(Vector2(64, 40), 19), STONE_LIGHT, 2.5, INK)
	c.fill(Canvas.ellipse(Vector2(64, 24), Vector2(11, 6)), STONE, 1.0)
	c.fill(_rect(56, 40, 5, 2), INK)
	c.fill(_rect(68, 40, 5, 2), INK)
	c.fill(_rect(61, 48, 7, 2), Color(0.45, 0.3, 0.35))
	c.fill(Canvas.circle(Vector2(46, 90), 5.0), MOSS)
	c.fill(Canvas.ellipse(Vector2(82, 108), Vector2(8, 4)), MOSS)


static func _draw_fox_statue(c: Canvas) -> void:
	_shadow(c, Vector2(64, 120), 34)
	c.fill(_rect(30, 108, 68, 12), STONE_DARK, 2.5, INK)
	c.fill(_poly([Vector2(44, 108), Vector2(84, 108), Vector2(80, 62), Vector2(48, 62)]), STONE, 2.5, INK)
	c.fill(Canvas.ellipse(Vector2(96, 98), Vector2(16, 9), -0.7), STONE_LIGHT, 2.5, INK)
	c.fill(_poly([Vector2(46, 64), Vector2(82, 64), Vector2(64, 82)]), RED, 2.0, INK)
	c.fill(_poly([Vector2(42, 46), Vector2(40, 12), Vector2(56, 28), Vector2(72, 28), Vector2(88, 12), Vector2(86, 46),
			Vector2(76, 64), Vector2(52, 64)]), STONE_LIGHT, 2.5, INK)
	c.fill(_poly([Vector2(52, 44), Vector2(60, 46), Vector2(58, 50)]), INK)
	c.fill(_poly([Vector2(76, 44), Vector2(68, 46), Vector2(70, 50)]), INK)
	c.fill(Canvas.circle(Vector2(64, 56), 3.0), INK)


static func _draw_soul_flames(c: Canvas) -> void:
	_shadow(c, Vector2(64, 120), 36)
	for spec: Array in [[40.0, 74.0, 34.0, 0.6], [68.0, 38.0, 44.0, 1.0], [92.0, 84.0, 28.0, 0.5]]:
		var x: float = spec[0]
		var y: float = spec[1]
		var r: float = spec[2]
		_glow(c, Vector2(x, y), r * 1.1, SPIRIT)
		var tail := _poly([Vector2(x - r * 0.45, y + r * 0.1), Vector2(x, y - r * 0.7), Vector2(x + r * 0.45, y + r * 0.1),
				Vector2(x + r * 0.15, y + r * 1.0), Vector2(x - r * 0.1, y + r * 1.5)])
		c.fill(tail, Color(SPIRIT_DEEP.r, SPIRIT_DEEP.g, SPIRIT_DEEP.b, 0.75), 1.5, INK)
		c.fill(Canvas.circle(Vector2(x, y + r * 0.1), r * 0.5), SPIRIT, 1.5, INK)
		c.fill(Canvas.circle(Vector2(x - r * 0.1, y), r * 0.22), SPIRIT_CORE)


static func _draw_charm_stake(c: Canvas) -> void:
	_shadow(c, Vector2(64, 120), 22)
	c.fill(_rect(58, 12, 12, 108), WOOD, 2.5, INK)
	c.fill(_rect(40, 26, 48, 7), WOOD_DARK, 2.0, INK)
	for spec: Array in [[44.0, 38.0, 22.0], [64.0, 50.0, 32.0], [84.0, 38.0, 26.0]]:
		var x: float = spec[0]
		var y: float = spec[1]
		var h: float = spec[2]
		c.fill(_rect(x - 7, y, 14, h), PAPER, 2.0, INK)
		c.fill(_rect(x - 1.5, y + 4, 3, h - 10), RED)
		c.fill(_rect(x - 4, y + 7, 8, 2), RED)
	c.fill(_rect(54, 104, 20, 6), STONE, 2.0, INK)


static func _draw_grave_marker(c: Canvas) -> void:
	_shadow(c, Vector2(64, 120), 34)
	c.fill(Canvas.ellipse(Vector2(64, 114), Vector2(40, 9)), MOSS, 2.0, INK)
	c.fill(_poly([Vector2(36, 114), Vector2(40, 40), Vector2(48, 16), Vector2(72, 12), Vector2(88, 38), Vector2(92, 112)]),
			STONE, 3.0, INK)
	c.fill(_poly([Vector2(60, 16), Vector2(72, 12), Vector2(80, 24), Vector2(66, 34), Vector2(70, 46), Vector2(60, 40)]),
			STONE_DARK)
	c.fill(_rect(52, 54, 26, 4), STONE_DARK)
	c.fill(_rect(58, 64, 14, 4), STONE_DARK)
	c.fill(_rect(54, 74, 22, 4), STONE_DARK)
	c.fill(_poly([Vector2(38, 90), Vector2(50, 84), Vector2(56, 100), Vector2(40, 108)]), MOSS)
	_flame(c, Vector2(94, 112), 20, 10, SPIRIT, SPIRIT_CORE)


static func _draw_bone_pile(c: Canvas) -> void:
	_shadow(c, Vector2(64, 118), 46)
	for spec: Array in [[Vector2(22, 106), Vector2(80, 82)], [Vector2(30, 84), Vector2(100, 108)], [Vector2(40, 110), Vector2(108, 96)]]:
		var a: Vector2 = spec[0]
		var b: Vector2 = spec[1]
		c.fill(Canvas.capsule(a, b, 9.0), BONE, 2.0, INK)
		c.fill(Canvas.circle(a, 6.0), BONE, 2.0, INK)
		c.fill(Canvas.circle(b, 6.0), BONE, 2.0, INK)
	c.fill(Canvas.ellipse(Vector2(62, 68), Vector2(23, 21)), BONE, 3.0, INK)
	c.fill(_rect(48, 80, 28, 14), BONE, 3.0, INK)
	c.fill(Canvas.ellipse(Vector2(53, 68), Vector2(6.5, 7.5)), INK)
	c.fill(Canvas.ellipse(Vector2(72, 68), Vector2(6.5, 7.5)), INK)
	c.fill(Canvas.circle(Vector2(53, 69), 2.2), SPIRIT)
	c.fill(Canvas.circle(Vector2(72, 69), 2.2), SPIRIT)
	c.fill(_poly([Vector2(61, 76), Vector2(66, 76), Vector2(64, 82)]), INK)
	for x: float in [54.0, 62.0, 70.0]:
		c.fill(_rect(x - 1, 86, 2, 7), INK)


static func _draw_glow_mushrooms(c: Canvas) -> void:
	_shadow(c, Vector2(64, 118), 44)
	for spec: Array in [[36.0, 78.0, 22.0, 0], [64.0, 54.0, 30.0, 1], [94.0, 84.0, 18.0, 0], [78.0, 98.0, 14.0, 1]]:
		var x: float = spec[0]
		var top: float = spec[1]
		var r: float = spec[2]
		var cap: Color = SPIRIT_DEEP if int(spec[3]) == 0 else VIOLET
		_glow(c, Vector2(x, top), r * 1.4, cap)
		c.fill(_rect(x - r * 0.2, top, r * 0.4, 114 - top), Color(0.85, 0.9, 0.95), 2.0, INK)
		c.fill(_poly([Vector2(x - r, top + 2), Vector2(x - r * 0.8, top - r * 0.5), Vector2(x, top - r * 0.85),
				Vector2(x + r * 0.8, top - r * 0.5), Vector2(x + r, top + 2)]), cap, 2.5, INK)
		for dx: float in [-0.5, 0.1, 0.55]:
			c.fill(Canvas.circle(Vector2(x + r * dx, top - r * 0.35), r * 0.13), SPIRIT_CORE)


static func _draw_wind_chime(c: Canvas) -> void:
	_shadow(c, Vector2(64, 122), 18)
	c.fill(_rect(60, 14, 8, 108), WOOD, 2.5, INK)
	c.fill(_rect(24, 16, 80, 7), WOOD_DARK, 2.5, INK)
	for k: int in 5:
		var x: float = 32.0 + k * 16.0
		var len: float = [46.0, 62.0, 52.0, 70.0, 42.0][k]
		c.fill(_rect(x - 0.8, 23, 1.6, 12), Color(0.8, 0.8, 0.9))
		c.fill(_rect(x - 4, 35, 8, len), SPIRIT if k % 2 == 0 else VIOLET, 2.0, INK)
		c.fill(_rect(x - 2, 38, 2, len - 8), Color(1, 1, 1, 0.5))
	c.fill(Canvas.circle(Vector2(64, 98), 4.0), PAPER, 1.5, INK)
	c.fill(_rect(63, 74, 2, 22), Color(0.8, 0.8, 0.9))
	c.fill(_poly([Vector2(58, 98), Vector2(70, 98), Vector2(72, 112), Vector2(56, 112)]), PAPER, 1.5, INK)


static func _draw_spirit_mirror(c: Canvas) -> void:
	_shadow(c, Vector2(64, 122), 34)
	c.fill(_poly([Vector2(34, 120), Vector2(46, 98), Vector2(58, 120)]), WOOD_DARK, 2.5, INK)
	c.fill(_poly([Vector2(70, 120), Vector2(82, 98), Vector2(94, 120)]), WOOD_DARK, 2.5, INK)
	_glow(c, Vector2(64, 60), 50, Color(0.7, 0.85, 1.0))
	c.fill(Canvas.ellipse(Vector2(64, 56), Vector2(36, 48)), WOOD, 3.0, INK)
	c.fill(Canvas.ellipse(Vector2(64, 56), Vector2(29, 41)), Color(0.7, 0.88, 1.0), 1.5, INK)
	c.fill(Canvas.ellipse(Vector2(64, 60), Vector2(20, 30)), Color(0.5, 0.75, 0.95))
	c.fill(_poly([Vector2(46, 32), Vector2(56, 22), Vector2(48, 50)]), Color(1, 1, 1, 0.55))
	c.fill(_poly([Vector2(70, 28), Vector2(76, 50), Vector2(66, 72), Vector2(72, 88), Vector2(68, 90), Vector2(60, 72),
			Vector2(70, 50), Vector2(66, 30)]), Color(0.15, 0.2, 0.4, 0.85))
	c.fill(Canvas.circle(Vector2(64, 6), 6.0), RED, 2.0, INK)


static func _draw_torii_fragment(c: Canvas) -> void:
	_shadow(c, Vector2(64, 122), 56)
	c.fill(_rect(16, 24, 18, 98), RED, 3.0, INK)
	c.fill(_rect(18, 108, 14, 14), STONE_DARK, 2.0, INK)
	c.fill(_poly([Vector2(92, 122), Vector2(90, 56), Vector2(98, 40), Vector2(106, 70), Vector2(110, 122)]), RED, 3.0, INK)
	c.fill(_poly([Vector2(8, 22), Vector2(88, 16), Vector2(78, 30), Vector2(14, 34)]), RED_DARK, 3.0, INK)
	c.fill(_poly([Vector2(16, 42), Vector2(76, 40), Vector2(76, 50), Vector2(16, 52)]), RED, 2.5, INK)
	c.fill(_poly([Vector2(98, 118), Vector2(102, 106), Vector2(112, 116), Vector2(108, 124)]), WOOD_DARK)
	c.fill(Canvas.ellipse(Vector2(60, 112), Vector2(14, 6)), MOSS)
	_flame(c, Vector2(62, 112), 22, 10, SPIRIT, SPIRIT_CORE)
