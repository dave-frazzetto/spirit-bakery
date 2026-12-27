extends SceneTree
## Draws the stand-in strips of the platform's effects (ADR `platform-effects-are-hard-stepped-pixel-strips`): Obi's
## bolts, the leaves, chips and poof of a gathering spot, and the ward, glows, flames and sparks of his casts. Every frame
## is a square, side by side, at 32 px per metre, in palette colours; only a glow has see-through steps. A finished
## drawing goes in `assets/art/dungeon/effects/` and is set in `gather_fx_settings.tres` or `cast_settings.tres`.
##   $GODOT --headless --path . -s tools/art/build_effect_strips.gd    (then --import)

const Ownership := preload("res://tools/art/art_ownership.gd")
const ArtPalette := preload("res://tools/art/art_palette.gd")
const OUT_DIR := "res://assets/art/dungeon/effects"
## Letter of a drawing below -> the shade of its ramp.
const SHADE_OF: Dictionary[String, String] = {"d": "dark", "s": "shadow", "b": "base", "l": "light"}
## The see-through steps of a glow. Obi shows through the middle of his.
const CLEAR := 0.15
const FAINT := 0.3
const HALF := 0.5
const STRONG := 0.7

const LEAF: Array[Array] = [
	["......", "...bb.", ".bbss.", ".bssd.", ".dd...", "......"],
	["......", "......", ".bbss.", "..sdd.", "......", "......"],
	["......", ".bb...", ".bssb.", "..ssd.", "....d.", "......"],
	["......", "..b...", "..bs..", "..ss..", "..d...", "......"],
	["......", "......", "..bs..", "..sd..", "......", "......"],
	["......", "......", "..s...", "......", "......", "......"],
]
const CHIP: Array[Array] = [
	["......", "...ll.", "..lbb.", ".lbbs.", ".bss..", "......"],
	["......", ".llll.", ".bbbs.", ".ssss.", "......", "......"],
	["......", ".ll...", ".lbb..", "..bbs.", "...ss.", "......"],
	["..ll..", "..lb..", "..bb..", "..bs..", "..ss..", "......"],
	["......", "......", "..lb..", "..bs..", "......", "......"],
	["......", "......", "..b...", "......", "......", "......"],
]
const FLAME: Array[Array] = [
	["...b....", "...bb...", "..bbb.s.", ".sblbbs.", ".sbllbs.", ".sbllbs.", "..sbbs..", "........"],
	["....s...", "...b....", "..bbb...", "..bllbs.", ".sbllbs.", "..sbbs..", "...ss...", "........"],
	["........", "...s....", "...bs...", "..sbb...", "..sbbs..", "...ss...", "........", "........"],
	["........", "........", "...s....", "...ss...", "....d...", "........", "........", "........"],
]
## "w" is Witch white light.
const SPARK: Array[Array] = [
	["..l..", "..l..", "llwll", "..l..", "..l.."],
	[".....", ".l.l.", "..w..", ".l.l.", "....."],
	[".....", "..l..", ".lwl.", "..l..", "....."],
	[".....", "..b..", ".blb.", "..b..", "....."],
	[".....", ".....", "..b..", ".....", "....."],
]
const SPARK_RAMPS: Dictionary[String, String] = {
	"spark_blue": "Obi blue", "spark_purple": "Witch purple", "spark_pink": "Link pink", "spark_yellow": "Moonlight yellow"}
## Pixels across the glow of each tier, and its shades: the outer band, the ring inside it, the middle.
const GLOWS: Array[Array] = [
	[29, "Witch white dark", "Witch white shadow", "Witch white light"],
	[39, "Moonlight yellow base", "Moonlight yellow light", "Moonlight yellow light"],
	[49, "Moonlight yellow dark", "Moonlight yellow shadow", "Moonlight yellow base"],
	[57, "Link pink shadow", "Link pink base", "Link pink light"],
]
const WARD_FRAMES := 14
const WARD_SIDE := 112

var _palette := ArtPalette.new()
var _failed: bool = false


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_save("bolt_small", _bolt(32, 7.0, "Witch purple"))
	_save("bolt_big", _bolt(50, 11.0, "Obi blue"))
	_save("leaf", _drawn(LEAF, "Green"))
	_save("chip", _drawn(CHIP, "Bakery warm"))
	_save("poof", _poof())
	_save("ward", _ward("Obi blue"))
	_save("flame", _drawn(FLAME, "Moonlight yellow"))
	for id: String in SPARK_RAMPS:
		_save(id, _drawn(SPARK, SPARK_RAMPS[id]))
	for tier: int in GLOWS.size():
		_save("glow_%d" % tier, _glow(GLOWS[tier]))
	print("EFFECT_STRIPS_FAILED" if _failed else "EFFECT_STRIPS_DONE")
	quit(1 if _failed else 0)


func _save(id: String, image: Image) -> void:
	var path: String = "%s/%s.png" % [OUT_DIR, id]
	var foreign: int = _palette.foreign_pixels(image)
	var error: Error = Ownership.new().save_png(image, path)
	_failed = _failed or foreign > 0 or error != OK
	print("%s %s: %s, %d foreign pixels" % [path, image.get_size(), error_string(error), foreign])


func _strip(side: int, frames: int) -> Image:
	return Image.create(side * frames, side, false, Image.FORMAT_RGBA8)


func _drawn(frames: Array[Array], ramp: String) -> Image:
	var side: int = frames[0].size()
	var image: Image = _strip(side, frames.size())
	for f: int in frames.size():
		for y: int in side:
			var row: String = frames[f][y]
			for x: int in side:
				if row[x] == "w":
					image.set_pixel(f * side + x, y, _palette.named("Witch white light"))
				elif row[x] != ".":
					image.set_pixel(f * side + x, y, _palette.named("%s %s" % [ramp, SHADE_OF[row[x]]]))
	return image


## Two frames of flight (the second twinkles), then the burst: a ring, and its last pieces.
func _bolt(side: int, radius: float, ramp: String) -> Image:
	var image: Image = _strip(side, 4)
	var white: Color = _palette.named("Witch white light")
	var light: Color = _palette.named(ramp + " light")
	var base: Color = _palette.named(ramp + " base")
	_paint(image, 0, side, func(at: Vector2) -> Color:
		var d: float = at.length()
		return white if d < radius * 0.4 else light if d < radius * 0.7 else Color(base, HALF) if d < radius else Color.TRANSPARENT)
	_paint(image, 1, side, func(at: Vector2) -> Color:
		var d: float = at.length()
		var ray: bool = minf(absf(at.x), absf(at.y)) < 1.0 and d < radius * 1.3
		return white if d < radius * 0.35 or (ray and d < radius) else light if d < radius * 0.55 or ray \
				else Color(base, HALF) if d < radius * 0.85 else Color.TRANSPARENT)
	_paint(image, 2, side, func(at: Vector2) -> Color:
		var d: float = at.length() / (side * 0.5)
		return white if d > 0.5 and d < 0.62 else light if d > 0.42 and d < 0.75 else Color(base, FAINT) if d < 0.42 \
				else Color.TRANSPARENT)
	_paint(image, 3, side, func(at: Vector2) -> Color:
		var d: float = at.length() / (side * 0.5)
		var piece: bool = absf(wrapf(at.angle(), -PI / 8.0, PI / 8.0)) < 0.13
		return Color.TRANSPARENT if not piece else light if d > 0.72 and d < 0.86 else base if d >= 0.86 and d < 0.98 \
				else Color.TRANSPARENT)
	return image


## A puff that swells, breaks up and leaves crumbs, lit from the top left.
func _poof() -> Image:
	var side: int = 16
	var image: Image = _strip(side, 5)
	var radii: Array[float] = [4.0, 6.0, 7.0, 7.5, 7.5]
	for f: int in radii.size():
		var r: float = radii[f]
		_paint(image, f, side, func(at: Vector2) -> Color:
			var d: float = at.length()
			# Round lobes on the rim.
			if d > r - 0.9 + 0.9 * cos(at.angle() * 5.0 + f):
				return Color.TRANSPARENT
			if f == 3 and (at - Vector2(1.5, 1.5)).length() < 4.5:
				return Color.TRANSPARENT
			if f == 4 and (d < 4.6 or absf(wrapf(at.angle() - 0.4, -PI / 5.0, PI / 5.0)) > 0.26):
				return Color.TRANSPARENT
			var lit: float = (at.x + at.y) / r
			return _palette.named("Witch white light" if lit < -0.6 else "Witch white base" if lit < 0.6 else "Witch white shadow"))
	return image


func _glow(spec: Array) -> Image:
	var side: int = spec[0]
	var image: Image = _strip(side, 1)
	_paint(image, 0, side, func(at: Vector2) -> Color:
		var d: float = at.length() / (side * 0.5)
		return Color.TRANSPARENT if d > 1.0 else Color(_palette.named(spec[1]), HALF) if d > 0.8 \
				else Color(_palette.named(spec[2]), STRONG) if d > 0.56 else Color(_palette.named(spec[3]), CLEAR))
	return image


## The ring around the witch, lying on the floor: frame k of n is k + 1 n-ths as wide as the square.
func _ward(ramp: String) -> Image:
	var image: Image = _strip(WARD_SIDE, WARD_FRAMES)
	var light: Color = _palette.named(ramp + " light")
	var base: Color = _palette.named(ramp + " base")
	for f: int in WARD_FRAMES:
		var outer: float = (f + 1) * WARD_SIDE * 0.5 / WARD_FRAMES
		_paint(image, f, WARD_SIDE, func(at: Vector2) -> Color:
			var inward: float = outer - at.length()
			if inward < 0.0:
				return Color.TRANSPARENT
			# Eight runes: little diamonds on the ring.
			var nearest: Vector2 = Vector2.from_angle(roundf(at.angle() / (PI / 4.0)) * PI / 4.0) * (outer - 3.0)
			var rune: float = absf(at.x - nearest.x) + absf(at.y - nearest.y)
			if outer > 16.0 and rune < 3.1:
				return _palette.named("Witch white light") if rune < 1.6 else light
			return base if inward < 1.0 else light if inward < 3.0 else base if inward < 4.0 \
					else Color(base, FAINT) if inward < 7.0 else Color.TRANSPARENT)
	return image


## Fills frame [param f] with what [param colour_at] says for each pixel's middle, measured from the frame's middle.
func _paint(image: Image, f: int, side: int, colour_at: Callable) -> void:
	for y: int in side:
		for x: int in side:
			image.set_pixel(f * side + x, y, colour_at.call(Vector2(x + 0.5, y + 0.5) - Vector2.ONE * side * 0.5))
