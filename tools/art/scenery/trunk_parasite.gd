extends "res://tools/art/scenery/parasite.gd"
## The parasite on the forest's columns. Their pieces stack, so nothing here runs across: veins wander upwards and pass the
## joins at the same place in every piece, and the few growths lie whole inside one piece.

## Where the veins cross a join, as shares of the shaft's width: the first one, and the heavy drawing's second.
const JOINS: Array[float] = [0.33, 0.69]
## How far a vein wanders from its join, in pixels: one bow over the piece, and a smaller double one.
const BOW := 3.0
const WAVE := 1.6


## A growth: its middle in the picture, its radius and its horns.
class Lump:
	var at: Vector2
	var radius: float
	var horns: int

	func _init(middle: Vector2, lump_radius: float, horn_count: int) -> void:
		at = middle
		radius = lump_radius
		horns = horn_count


## The red layer of a column piece. [param shaft] is the width of the shaft it belongs to; a foot passes it too, so its
## veins meet the shaft's. [param eye] is the size of the eye in the first lump
## of the heavy drawing (an index of [constant ParasiteEye.SIZES]), -1 for none; that lump must have
## room for it. [param shape] is what the lump round the eye looks like.
func paint_trunk(clean: Canvas, level: int, shaft: int, lumps: Array[Lump], eye: int = -1,
		shape: Shape = Shape.BY_SEED) -> Image:
	_clean = clean.image
	_size = clean.size
	_options = Options.shaped(shape)
	_canvas = Canvas.new(_size, hash([clean.rng.seed, level]))
	_canvas.grounded = false
	_rng = _canvas.rng
	_shades = Canvas.ArtPalette.new().shades()
	_read(clean)
	var shown: Array[Lump] = lumps.slice(0, 1) if level == LIGHT else lumps
	var scale: float = 0.55 if level == LIGHT else 1.0
	for i: int in (1 if level == LIGHT else 2):
		_upward_vein(shaft, i, level)
	# A ragged patch of red skin round each lump, longer than wide, with a few drips, so it grows out of the bark.
	var skin: PackedByteArray = _canvas.nothing()
	for lump: Lump in shown:
		skin = Canvas.join(skin, _canvas.blob(lump.at + Vector2(0, 1), Vector2(1.4, 1.9) * lump.radius * scale, 0.3, 5))
	_paint_skin(Canvas.overlap(skin, _flesh))
	for lump: Lump in shown:
		for side: float in [-0.7, 0.1, 0.8]:
			var x: int = roundi(lump.at.x + side * lump.radius * scale)
			var from: int = roundi(lump.at.y + lump.radius * scale)
			for y: int in range(from, mini(from + _rng.randi_range(2, 7), _size.y - 4)):
				_canvas.dot(x, y, "%s shadow" % RED, _flesh)
	for i: int in range(shown.size() - 1, -1, -1):
		if level == HEAVY and i == 0 and eye >= 0:
			_eyed_growth(shown[i].at, shown[i].radius, eye)
		else:
			_growth(shown[i].at, shown[i].radius * scale, shown[i].horns if level == HEAVY else 0)
	return _canvas.image


## One vein from the top join downwards. In a shaft it ends on the bottom join where it began; in a foot, lower than the
## shaft is wide, it runs out into a root.
func _upward_vein(shaft: int, which: int, level: int) -> void:
	var foot: bool = _size.y < 64
	var join_x: float = (_size.x - shaft) * 0.5 + JOINS[which] * shaft
	var way: float = -1.0 if which == 0 else 1.0
	var bright: int = _rng.randi_range(3, 5)
	var last: int = roundi(join_x)
	for y: int in _size.y:
		var along: float = float(y) / 64.0
		var at: float = join_x + way * BOW * sin(PI * along) - way * WAVE * sin(TAU * 2.0 * along)
		if foot:
			at += way * pow(float(y) / _size.y, 2.0) * _size.x * 0.17
		# It bends with a trunk that is narrower here.
		var x: int = clampi(floori(at), 0, _size.x - 1)
		while _clean.get_pixel(x, y).a8 < 255 and x != _size.x / 2:
			x += signi(_size.x / 2 - x)
		# Never a gap where it steps sideways.
		for between: int in range(mini(x, last), maxi(x, last) + 1):
			_canvas.dot(between, y, "%s %s" % [RED, "base" if (y / bright) % 3 == 1 else "shadow"])
		if level == HEAVY and which == 0:
			_canvas.dot(x + 1, y, EDGE)
		last = x
