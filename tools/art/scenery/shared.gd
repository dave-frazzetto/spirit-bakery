extends "res://tools/art/scenery/scenery_builder.gd"
## The pieces every biome shares: ground shadows, offerings and lights, gathering spots, the sacrificial well, the perk
## rooms' centrepieces, and the shop's spirit with his chains. Also draws the parasite over the installed bone pile, which stays as it is.
##   $GODOT --headless --path . -s tools/art/scenery/shared.gd -- <folder> [part of a name]

const ParasiteEye := preload("res://tools/art/scenery/parasite_eye.gd")
const BONE_PILE := "res://assets/art/dungeon/props/bone_pile.png"
const SHADOWS: Array[Vector2i] = [Vector2i(16, 6), Vector2i(24, 8), Vector2i(32, 12), Vector2i(56, 18), Vector2i(80, 24)]
const SHADOW_ALPHA := 0.45
## Where along the spirit's chains (0 = behind him, 1 = the far end) they turn a shade darker.
const CHAIN_SINKS: PackedFloat32Array = [0.5, 0.7, 0.87]
## The shades of a chain, dark to light: one step more than the ramp has.
const CHAIN_SHADES: Array[String] = ["Neutral dark", "Dungeon cold dark", "Neutral shadow", "Neutral base", "Neutral light"]


func _draw_all() -> void:
	for size: Vector2i in SHADOWS:
		piece("shadows/shadow_%dx%d" % [size.x, size.y], size, _shadow, false)
	piece("shadows/shadow_floating_66x16", Vector2i(66, 16), _floating_shadow, false)
	piece("props/parasite_eye", Vector2i(51, 51), _eye_sheet, false)
	piece("props/offering_bowl", Vector2i(24, 16), _offering_bowl, true, _small())
	piece("props/soul_flames", Vector2i(13, 19), _soul_flames, false)
	piece("props/glow_mushrooms", Vector2i(23, 18), _glow_mushrooms)
	_infect_bone_pile()
	var bush: Parasite.Options = _small(0.3, 0.6)
	bush.whole = true
	piece("spots/bush", Vector2i(35, 26), _bush, true, bush)
	var barrel: Parasite.Options = _small(0.4, 0.75)
	barrel.whole = true
	piece("spots/barrel", Vector2i(29, 32), _barrel, true, barrel)
	# One growth on the right of the crown; what runs down the trunk into the roots is drawn by hand, so that no
	# round lumps hang in the leaves like fruit.
	var tree := Parasite.Options.new()
	tree.cover = 0.16
	tree.growths = 0
	tree.growth_scale = 0.95
	tree.eye = Parasite.Eye.MEDIUM
	tree.heavy_at = Vector2(28, 16)
	_piece_with_heavy("spots/tree", Vector2i(38, 54), _tree, Parasite.Options.new(), tree, _tree_red)
	# The hole stays dark in both.
	var hole: Parasite.Options = _small(0.35, 0.65)
	hole.keep_clear = [Rect2(12, 14, 24, 10)]
	piece("features/sacrificial_well", Vector2i(48, 38), _well, true, hole)
	# Low pieces: the red takes the right side only, the ring of stones and the logs stay readable.
	var embers: Parasite.Options = _small(0.4, 1.05)
	embers.growths = 2
	embers.eye = Parasite.Eye.SMALL
	embers.heavy_at = Vector2(43, 30)
	embers.keep_clear = [Rect2(0, 0, 24, 42), Rect2(24, 36, 10, 6)]
	_piece_with_heavy("features/campfire", Vector2i(54, 42), _campfire.bind(true), Parasite.Options.new(), embers)
	_piece_with_heavy("features/campfire_spent", Vector2i(54, 42), _campfire.bind(false), Parasite.Options.new(), embers)
	piece("features/cauldron", Vector2i(61, 48), _cauldron)
	# The one eyed growth on the right end; the skull, the slab's left edge and the left leg stay bare stone.
	var slab: Parasite.Options = _small(0.32, 0.9)
	slab.growths = 2
	slab.eye = Parasite.Eye.MEDIUM
	slab.heavy_at = Vector2(52, 30)
	slab.keep_clear = [Rect2(0, 0, 24, 45), Rect2(24, 28, 16, 17)]
	_piece_with_heavy("features/altar", Vector2i(64, 45), _altar, Parasite.Options.new(), slab)
	piece("features/tea", Vector2i(26, 22), _tea, true, _small())
	piece("features/pastries", Vector2i(35, 19), _pastries, true, _small())
	# The red eats his cape and his chains, never his head: not even a growth that reaches past the collar.
	var cape: Parasite.Options = _small(0.36, 0.85)
	cape.eye = Parasite.Eye.NEVER
	cape.whole = true
	cape.seed_value = 6
	cape.keep_clear = [Rect2(24, 0, 46, 50), Rect2(0, 0, 90, 44)]
	cape.light_at = Vector2(66, 76)
	cape.heavy_at = Vector2(66, 72)
	piece("features/chained_spirit", Vector2i(90, 96), _chained_spirit, true, cape)
	var beside_him: Array[Rect2] = [Rect2(68, 108, 62, 72), Rect2(0, 0, 190, 78)]
	var few: Parasite.Options = _thin(0.8)
	few.keep_clear = beside_him
	few.light_at = Vector2(41, 122)
	var many: Parasite.Options = _thin(0.5)
	many.keep_clear = beside_him
	many.heavy_at = Vector2(150, 121)
	_piece_with_heavy("features/chained_spirit_chains", Vector2i(190, 180), _spirit_chains, few, many, Callable(),
			_links_red)


## For a small thing, so the heavy drawing still shows what it was.
func _small(cover: float = 0.3, growth_scale: float = 0.7) -> Parasite.Options:
	var options := Parasite.Options.new()
	options.cover = cover
	options.growth_scale = growth_scale
	return options


## For a chain: the red creeps over the links, the growths stay small.
func _thin(growth_scale: float) -> Parasite.Options:
	var options := Parasite.Options.new()
	options.growth_scale = growth_scale
	options.eye = Parasite.Eye.NEVER
	return options


## As piece(), with other options for the heavy drawing and, for it alone, [param more]: a func(red canvas, clean canvas)
## that paints on the parasite's layer. [param more_light] is the same for the light drawing.
func _piece_with_heavy(path: String, size: Vector2i, draw: Callable, light: Parasite.Options,
		heavy: Parasite.Options, more: Callable = Callable(), more_light: Callable = Callable()) -> void:
	if not _wanted(path):
		return
	var canvas := Canvas.new(size, hash(path))
	draw.call(canvas)
	_write(path, [PxoWriter.Layer.new("Drawing", [canvas.image])])
	for level: int in [Parasite.LIGHT, Parasite.HEAVY]:
		var red: Image = Parasite.new().paint(canvas, level, light if level == Parasite.LIGHT else heavy)
		var by_hand: Callable = more_light if level == Parasite.LIGHT else more
		if by_hand.is_valid():
			var layer := Canvas.new(size, 0)
			layer.image = red
			by_hand.call(layer, canvas)
		_write("%s_infected_%d" % [path, level], [PxoWriter.Layer.new("Drawing", [canvas.image]),
				PxoWriter.Layer.new("Parasite", [red])])


## Thick veins from the crown's growth down the trunk, into a ragged collar over the roots.
func _tree_red(red: Canvas, clean: Canvas) -> void:
	var on: PackedByteArray = clean.drawn()
	for i: int in on.size():
		if on[i] == 1 and clean.image.get_pixel(i % clean.size.x, i / clean.size.x) == clean.colour("Neutral dark"):
			on[i] = 0
	# The veins come out from under the growth, never over its eye.
	for eye: Vector3i in ParasiteEye.find(red.image):
		on = Canvas.cut(on, red.ellipse(Vector2(eye.x, eye.y) + Vector2.ONE * 0.5, Vector2.ONE * (ParasiteEye.SIZES[eye.z] * 0.5 + 1.5)))
	var veins: PackedByteArray = red.limb([Vector2(27, 18), Vector2(23, 24), Vector2(21, 30), Vector2(21.5, 37),
			Vector2(19, 43), Vector2(20, 50)], [1.4, 1.0, 0.8, 0.8, 0.8, 1.1])
	veins = red.join(veins, red.limb([Vector2(22, 30), Vector2(18, 34), Vector2(17.5, 40), Vector2(15, 47)],
			[0.7, 0.6, 0.6, 0.8]))
	var collar: PackedByteArray = red.polygon([Vector2(10, 54), Vector2(13, 50), Vector2(16, 49), Vector2(17, 52),
			Vector2(20, 48), Vector2(22, 52), Vector2(25, 50), Vector2(27, 52), Vector2(30, 54)])
	var flesh: PackedByteArray = Canvas.overlap(red.join(veins, collar), on)
	red.form(flesh, "Parasite red", 1, 1, 0, "Parasite red dark")
	red.line([Vector2(27, 19), Vector2(23, 25), Vector2(21, 31), Vector2(21, 36)], "Parasite red light", flesh)


## The bone pile's clean drawing is copied byte for byte (so installing skips it); only the two red ones are new.
func _infect_bone_pile() -> void:
	var path := "props/bone_pile"
	if not _wanted(path):
		return
	var clean: Image = Image.load_from_file(ProjectSettings.globalize_path(BONE_PILE))
	clean.convert(Image.FORMAT_RGBA8)
	var canvas := Canvas.new(clean.get_size(), hash(path))
	canvas.image = clean
	DirAccess.make_dir_recursive_absolute(_folder.path_join("props"))
	if DirAccess.copy_absolute(ProjectSettings.globalize_path(BONE_PILE), _folder.path_join(path + ".png")) != OK:
		_problems.append("cannot copy the bone pile")
	# An eye would hide the skull.
	var bones: Parasite.Options = _small()
	bones.eye = Parasite.Eye.NEVER
	for level: int in [Parasite.LIGHT, Parasite.HEAVY]:
		var red: Image = Parasite.new().paint(canvas, level, bones)
		_write("%s_infected_%d" % [path, level], [PxoWriter.Layer.new("Drawing", [clean]),
				PxoWriter.Layer.new("Parasite", [red])])


## The eyes the game blinks with: a square of 17 pixels each, small to large downwards, open, halfway and closed side by side.
func _eye_sheet(c: Canvas) -> void:
	for size: int in ParasiteEye.SIZES.size():
		for lids: int in 3:
			ParasiteEye.stamp(c, Vector2i(lids, size) * 17 + Vector2i.ONE * 8, size, lids as ParasiteEye.Lids)


func _shadow(c: Canvas) -> void:
	var half := Vector2(c.size) * 0.5
	var mask: PackedByteArray = c.ellipse(half, half)
	var shade: Color = c.colour("Neutral dark")
	shade.a = SHADOW_ALPHA
	for i: int in mask.size():
		if mask[i] == 1:
			c.image.set_pixel(i % c.size.x, i / c.size.x, shade)


## Under the spirit who hangs over the floor: fainter than a standing thing's, darker in the middle, in two hard steps.
func _floating_shadow(c: Canvas) -> void:
	var half := Vector2(c.size) * 0.5
	var outer: PackedByteArray = c.ellipse(half, half)
	var inner: PackedByteArray = c.ellipse(half, half * Vector2(0.66, 0.58))
	var shade: Color = c.colour("Neutral dark")
	for i: int in outer.size():
		if outer[i] == 1:
			shade.a = SHADOW_ALPHA if inner[i] == 1 else SHADOW_ALPHA * 0.6
			c.image.set_pixel(i % c.size.x, i / c.size.x, shade)


# --- Small things ----------------------------------------------------------------------------------------------------

func _offering_bowl(c: Canvas) -> void:
	# The back of the rim, what lies in the bowl, then its front wall.
	c.form(c.ellipse(Vector2(12, 7.5), Vector2(11, 4)), "Bakery warm", 1, 2)
	c.patch(c.ellipse(Vector2(12, 7.5), Vector2(9, 2.6)), "Bakery warm dark")
	c.form(c.ellipse(Vector2(9, 6), Vector2(3.6, 3.2)), "Witch white", 1, 2)
	c.form(c.ellipse(Vector2(15.5, 7), Vector2(2.6, 2.4)), "Link pink", 1, 1)
	c.form(c.ellipse(Vector2(13, 8), Vector2(2.2, 1.6)), "Moonlight yellow", 1, 1)
	var wall: PackedByteArray = Canvas.cut(c.polygon([Vector2(1, 8), Vector2(23, 8), Vector2(20.5, 12.5), Vector2(17, 14),
			Vector2(7, 14), Vector2(3.5, 12.5)]), c.ellipse(Vector2(12, 7.5), Vector2(9.5, 2.4)))
	c.form(wall, "Bakery warm", 2, 5)
	c.line([Vector2(6, 12), Vector2(17, 12)], "Bakery warm dark", wall)
	c.form(c.rect(Rect2(8, 14, 8, 1)), "Bakery warm", 0, 3)


func _soul_flames(c: Canvas) -> void:
	c.stamp(Vector2i.ZERO, [
		".............",
		".......o.....",
		"......oBo....",
		"......oBo....",
		".....oBBo....",
		".....oBBBo...",
		"....oLBBBo...",
		"...oLBBBBBo..",
		"..oLBBLBBSo..",
		"..oLBLWLBSSo.",
		".oLBBLWLBBSo.",
		".oLBLWWWLBSo.",
		".oLBLWWWLBSo.",
		".oBBLWWWLSSo.",
		"..oBBLWLBSo..",
		"..oSBBBBSSo..",
		"...oSSSSSo...",
		"....ooooo....",
		".............",
	], {"o": "Obi blue dark", "S": "Obi blue shadow", "B": "Obi blue base", "L": "Obi blue light", "W": "Witch white light"})


func _glow_mushrooms(c: Canvas) -> void:
	_mushroom(c, Vector2(15, 7), Vector2(7.5, 6), 17, 2.0)
	_mushroom(c, Vector2(6, 12.5), Vector2(5, 3.8), 17, 1.5)


## A cap (the upper half of an ellipse round [param middle]) on a stalk that reaches the ground.
func _mushroom(c: Canvas, middle: Vector2, radii: Vector2, foot: int, stalk: float) -> void:
	c.form(c.polygon([Vector2(middle.x - stalk, middle.y), Vector2(middle.x + stalk, middle.y),
			Vector2(middle.x + stalk + 0.5, foot), Vector2(middle.x - stalk - 0.5, foot)]), "Witch white", 1, 2)
	var cap: PackedByteArray = Canvas.cut(c.ellipse(middle + Vector2(0, 0.5), radii),
			c.rect(Rect2(0, middle.y + radii.y * 0.3, c.size.x, c.size.y)))
	c.form(cap, "Obi blue", 2, 3)
	c.patch(c.rect(Rect2(middle.x - radii.x * 0.5, middle.y - radii.y * 0.55, 2, 2)), "Witch white light", cap)
	c.patch(c.rect(Rect2(middle.x + radii.x * 0.2, middle.y - radii.y * 0.15, 1, 1)), "Obi blue light", cap)


# --- Gathering spots -------------------------------------------------------------------------------------------------

## A clump of leaves: a lumpy ball with a few light and dark leaf marks.
func _leaves(c: Canvas, middle: Vector2, radii: Vector2, step: int = 0) -> void:
	var clump: PackedByteArray = c.blob(middle, radii, 0.13, 7)
	c.form(clump, "Moss", 2, 4, step)
	var shades: PackedStringArray = ["Moss dark", "Moss shadow", "Moss base", "Moss light"]
	for i: int in roundi(radii.x * radii.y / 14.0):
		var at: Vector2 = middle + Vector2(c.rng.randf_range(-0.6, 0.6), c.rng.randf_range(-0.6, 0.6)) * radii
		var upper: bool = at.y < middle.y
		c.line([at, at + Vector2(1, -1), at + Vector2(2, 0)], shades[(3 if upper else 1) + step], Canvas.cut(clump,
				c.grow(Canvas.cut(c.drawn(), clump))))


func _bush(c: Canvas) -> void:
	_leaves(c, Vector2(12, 11), Vector2(9, 9), -1)
	_leaves(c, Vector2(24, 10), Vector2(9, 8.5), -1)
	_leaves(c, Vector2(8.5, 18), Vector2(7.5, 7))
	_leaves(c, Vector2(26.5, 18), Vector2(7.5, 6.8))
	_leaves(c, Vector2(17.5, 17), Vector2(9.5, 8.5))
	for at: Vector2i in [Vector2i(7, 15), Vector2i(15, 12), Vector2i(22, 19), Vector2i(28, 15), Vector2i(13, 20),
			Vector2i(24, 7)]:
		c.stamp(at, [".oo.", "oLBo", "oBSo", ".oo."], {"o": "Neutral dark", "L": "Link pink light",
				"B": "Link pink base", "S": "Link pink shadow"})


func _barrel(c: Canvas) -> void:
	var body: PackedByteArray = c.polygon([Vector2(4, 6), Vector2(25, 6), Vector2(27.5, 12), Vector2(28, 18),
			Vector2(27, 24), Vector2(24, 31), Vector2(5, 31), Vector2(2, 24), Vector2(1, 18), Vector2(1.5, 12)])
	c.column(body, "Bakery warm", -1)
	for x: int in [7, 12, 18, 23]:
		var lean: float = (x - 14.5) * 0.12
		c.line([Vector2(x, 7), Vector2(x + lean, 18), Vector2(x, 30)], "Bakery warm dark", body)
	for y: int in [10, 23]:
		var hoop: PackedByteArray = Canvas.overlap(body, c.cut(c.ellipse(Vector2(14.5, y), Vector2(17, 4.6)),
				c.ellipse(Vector2(14.5, y - 1.7), Vector2(17, 4.6))))
		c.form(hoop, "Neutral", 2, 6)
	c.form(c.ellipse(Vector2(14.5, 6), Vector2(10.5, 4.2)), "Bakery warm", 1, 2)
	var lid: PackedByteArray = c.ellipse(Vector2(14.5, 6), Vector2(8.5, 2.8))
	c.patch(lid, "Bakery warm shadow")
	c.line([Vector2(8, 5), Vector2(21, 5)], "Bakery warm dark", lid)
	c.line([Vector2(8, 7), Vector2(21, 7)], "Bakery warm dark", lid)


func _tree(c: Canvas) -> void:
	_leaves(c, Vector2(10, 18), Vector2(9, 9), -1)
	_leaves(c, Vector2(28, 17), Vector2(9, 9), -1)
	c.form(c.limb([Vector2(17, 38), Vector2(12, 31), Vector2(9, 24)], [2.6, 1.6]), "Earth", 1, 2, -1)
	c.form(c.limb([Vector2(21, 36), Vector2(26, 29), Vector2(30, 23)], [2.6, 1.6]), "Earth", 1, 2, -1)
	var trunk: PackedByteArray = c.polygon([Vector2(16, 24), Vector2(22, 24), Vector2(22.5, 38), Vector2(23.5, 46),
			Vector2(27, 50), Vector2(31, 53), Vector2(22, 53), Vector2(19, 51), Vector2(16, 53), Vector2(7, 53),
			Vector2(12, 49), Vector2(15, 44), Vector2(16, 36)])
	c.column(trunk, "Earth")
	c.line([Vector2(18, 33), Vector2(18, 40), Vector2(17, 46)], "Earth dark", trunk)
	c.line([Vector2(20, 41), Vector2(21, 48)], "Earth dark", trunk)
	_leaves(c, Vector2(19, 11), Vector2(11, 9.5))
	_leaves(c, Vector2(9.5, 24), Vector2(8, 7))
	_leaves(c, Vector2(29.5, 24), Vector2(7.5, 6.5))
	_leaves(c, Vector2(19.5, 24), Vector2(10, 8))


# --- The sacrificial well --------------------------------------------------------------------------------------------

func _stone(c: Canvas, middle: Vector2, radii: Vector2, step: int = 0, ramp: String = "Dungeon cold") -> PackedByteArray:
	var mask: PackedByteArray = c.blob(middle, radii, 0.1, 3)
	c.form(mask, ramp, 1, 3, step)
	return mask


## A natural hole in the ground with a lip of uneven stones, blood running over its front.
func _well(c: Canvas) -> void:
	_stone(c, Vector2(9, 14), Vector2(7, 7), -1)
	_stone(c, Vector2(39, 13), Vector2(7, 8), -1)
	_stone(c, Vector2(18, 9), Vector2(8, 7), -1)
	_stone(c, Vector2(30, 8), Vector2(7.5, 7), -1)
	c.form(c.ellipse(Vector2(24, 19), Vector2(20, 10)), "Dungeon cold", 1, 2, -1)
	c.patch(c.ellipse(Vector2(24, 19), Vector2(17, 8)), "Neutral dark")
	c.patch(Canvas.cut(c.ellipse(Vector2(24, 19), Vector2(17, 8)), c.ellipse(Vector2(24, 22), Vector2(18, 8))),
			"Dungeon cold dark")
	_stone(c, Vector2(6, 23), Vector2(5.5, 7))
	_stone(c, Vector2(42, 22), Vector2(5.5, 7.5))
	_stone(c, Vector2(13, 29), Vector2(8, 6.5))
	_stone(c, Vector2(36, 29), Vector2(7.5, 7))
	_stone(c, Vector2(25, 31), Vector2(8.5, 6))
	# The blood: a pool on the lip and two runs down the front.
	c.form(c.join(c.ellipse(Vector2(23, 26), Vector2(4.5, 1.5)), c.limb([Vector2(21, 26), Vector2(20.5, 33)], [1.1, 0.7])),
			"Parasite red", 1, 1, 0, "Parasite red dark")
	c.form(c.limb([Vector2(26, 26), Vector2(27, 29)], [0.9, 0.6]), "Parasite red", 0, 1, 0, "Parasite red dark")
	c.line([Vector2(9, 26), Vector2(12, 29), Vector2(11, 32)], "Dungeon cold dark")
	c.line([Vector2(37, 25), Vector2(39, 29)], "Dungeon cold dark")


# --- Centrepieces ----------------------------------------------------------------------------------------------------

func _flame(c: Canvas, middle: float, foot: float, width: float, height: float, lean: float) -> PackedByteArray:
	return c.polygon(c.curve([Vector2(middle - width * 0.3, foot), Vector2(middle - width * 0.5, foot - height * 0.28),
			Vector2(middle - width * 0.22, foot - height * 0.56), Vector2(middle + lean, foot - height)])
			+ c.curve([Vector2(middle + lean, foot - height), Vector2(middle + width * 0.18, foot - height * 0.56),
			Vector2(middle + width * 0.5, foot - height * 0.28), Vector2(middle + width * 0.3, foot)]))


func _log(c: Canvas, from: Vector2, to: Vector2, step: int, ramp: String) -> void:
	c.form(c.limb([from, to], [3.4, 3.4]), ramp, 1, 2, step)
	c.form(c.ellipse(from, Vector2(2.4, 2.8)), ramp, 1, 1, mini(step + 1, 0))
	c.dot(int(from.x), int(from.y), ramp + " dark")


func _campfire(c: Canvas, lit: bool) -> void:
	# The back of the stone ring.
	for stone: Vector3 in [Vector3(12, 30, 4.5), Vector3(21, 28, 4), Vector3(33, 28, 4.5), Vector3(42, 30, 4)]:
		_stone(c, Vector2(stone.x, stone.y), Vector2(stone.z, stone.z * 0.8), -1, "Neutral")
	if lit:
		var outer: PackedByteArray = c.join(c.join(_flame(c, 27, 35, 24, 33, 2), _flame(c, 18, 34, 11, 20, -3)),
				_flame(c, 36, 34, 11, 23, 3))
		c.form(outer, "Moonlight yellow", 0, 0, -1, "Moonlight yellow dark")
		c.patch(_flame(c, 27, 35, 17, 24, -1), "Moonlight yellow base", outer)
		c.patch(_flame(c, 27, 35, 9, 14, 1), "Moonlight yellow light", outer)
		c.stamp(Vector2i(14, 8), ["oo", "Bo", "oo"], {"o": "Moonlight yellow shadow", "B": "Moonlight yellow base"})
		c.stamp(Vector2i(40, 5), ["oo", "oB"], {"o": "Moonlight yellow shadow", "B": "Moonlight yellow base"})
	else:
		c.form(c.blob(Vector2(27, 33), Vector2(15, 6), 0.1, 6), "Neutral", 2, 4)
		for i: int in 26:
			var at := Vector2(c.rng.randf_range(15, 39), c.rng.randf_range(29, 36))
			c.line([at, at + Vector2(1, 0)], "Neutral shadow" if i % 3 != 0 else "Neutral light", c.drawn())
	var ramp: String = "Bakery warm" if lit else "Neutral"
	_log(c, Vector2(13, 29), Vector2(38, 35), -1, ramp)
	_log(c, Vector2(41, 29), Vector2(16, 35), -1, ramp)
	for stone: Vector3 in [Vector3(7, 35, 5), Vector3(16, 38, 5), Vector3(27, 38, 5.5), Vector3(38, 38, 5),
			Vector3(47, 35, 5)]:
		_stone(c, Vector2(stone.x, stone.y), Vector2(stone.z, stone.z * 0.72), 0, "Neutral")


func _cauldron(c: Canvas) -> void:
	for x: float in [14.0, 46.0]:
		c.form(c.polygon([Vector2(x - 3, 38), Vector2(x + 4, 38), Vector2(x + 2, 47), Vector2(x - 2, 47)]), "Neutral", 1,
				2, -2)
	# Ring handles at the sides, behind the pot.
	for x: float in [6.0, 54.0]:
		c.form(Canvas.cut(c.ellipse(Vector2(x, 23), Vector2(5, 6)), c.ellipse(Vector2(x, 23), Vector2(2.4, 3.4))),
				"Neutral", 1, 2, -1)
	var pot: PackedByteArray = c.polygon(c.curve([Vector2(10, 14), Vector2(6, 25), Vector2(9, 36), Vector2(18, 43),
			Vector2(30.5, 45), Vector2(43, 43), Vector2(52, 36), Vector2(55, 25), Vector2(51, 14)]))
	c.column(pot, "Dungeon cold", -1)
	c.line(c.curve([Vector2(8, 27), Vector2(30, 33), Vector2(53, 27)]), "Dungeon cold dark", pot)
	c.form(c.ellipse(Vector2(30.5, 13), Vector2(25, 8.5)), "Dungeon cold", 2, 4)
	var brew: PackedByteArray = c.ellipse(Vector2(30.5, 13), Vector2(21, 5.8))
	c.outline(brew)
	c.patch(brew, "Green shadow")
	c.patch(c.ellipse(Vector2(29, 14), Vector2(17, 4.2)), "Green base", brew)
	for bubble: Vector3 in [Vector3(20, 13, 3), Vector3(38, 12, 4), Vector3(29, 8, 2.5)]:
		var mask: PackedByteArray = c.ellipse(Vector2(bubble.x, bubble.y), Vector2(bubble.z, bubble.z))
		c.form(mask, "Green", 1, 1, 0, "Green dark")
		c.dot(int(bubble.x) - 1, int(bubble.y) - 1, "Green light")
	c.stamp(Vector2i(34, 2), [".oo.", "oLBo", ".oo."], {"o": "Green dark", "L": "Green light", "B": "Green base"})
	# The brew running over the lip.
	c.form(c.join(c.limb([Vector2(16, 18), Vector2(15.5, 29)], [2.0, 1.2]), c.ellipse(Vector2(17, 18.5), Vector2(4, 2))),
			"Green", 1, 1, 0, "Green dark")


## A rough slab on two boulders, with a shallow hollow that the blood runs out of.
func _altar(c: Canvas) -> void:
	_stone(c, Vector2(32, 34), Vector2(16, 12), -1)
	_stone(c, Vector2(14, 33), Vector2(10, 12))
	_stone(c, Vector2(50, 33), Vector2(10, 12))
	var slab: PackedByteArray = c.polygon([Vector2(2, 17), Vector2(8, 12), Vector2(24, 10.5), Vector2(46, 11),
			Vector2(59, 13), Vector2(63, 18), Vector2(61, 26), Vector2(48, 28), Vector2(30, 27), Vector2(12, 28),
			Vector2(3, 25)])
	c.form(slab, "Dungeon cold", 2, 4)
	var top: PackedByteArray = c.polygon([Vector2(4, 17), Vector2(9, 13), Vector2(25, 12), Vector2(46, 12.5),
			Vector2(58, 14), Vector2(61, 18), Vector2(52, 20), Vector2(30, 19), Vector2(10, 20)])
	c.patch(top, "Dungeon cold light")
	c.line([Vector2(4, 18), Vector2(10, 21), Vector2(30, 20), Vector2(52, 21), Vector2(61, 19)], "Dungeon cold shadow")
	c.line([Vector2(50, 22), Vector2(52, 26)], "Dungeon cold dark")
	c.line([Vector2(10, 22), Vector2(9, 25), Vector2(11, 27)], "Dungeon cold dark")
	var blood: PackedByteArray = c.ellipse(Vector2(31, 15.5), Vector2(9, 2.4))
	for run: Array in [[26, 30], [33, 36], [39, 23]]:
		blood = c.join(blood, c.limb([Vector2(run[0], 16), Vector2(run[0] + 0.5, run[1])], [1.0, 0.6]))
		blood = c.join(blood, c.ellipse(Vector2(run[0] + 0.5, run[1]), Vector2(1.1, 1.4)))
	c.form(blood, "Parasite red", 1, 1, -1, "Parasite red dark")
	# A skull and two horns of stone on the slab.
	c.form(c.join(c.ellipse(Vector2(12, 9), Vector2(5, 4.5)), c.rect(Rect2(10, 12, 5, 4))), "Neutral", 1, 2, 1)
	c.stamp(Vector2i(9, 9), ["oo.oo", "oo.oo", ".....", "..o.."], {"o": "Neutral dark"})
	c.stamp(Vector2i(10, 14), ["o.o.o"], {"o": "Neutral shadow"})
	_stone(c, Vector2(51, 9), Vector2(3.5, 7))
	_stone(c, Vector2(56, 11), Vector2(2.5, 4.5))


func _tea(c: Canvas) -> void:
	c.form(Canvas.cut(c.ellipse(Vector2(4, 12), Vector2(3.5, 4)), c.ellipse(Vector2(4, 12), Vector2(1.5, 2))),
			"Witch white", 1, 1, -1)
	c.form(c.limb([Vector2(14, 15), Vector2(18, 11), Vector2(19.5, 7)], [2.0, 1.1]), "Witch white", 1, 1)
	var pot: PackedByteArray = c.ellipse(Vector2(10, 14), Vector2(7.5, 7))
	c.form(pot, "Witch white", 2, 3)
	c.patch(c.rect(Rect2(2, 13, 16, 3)), "Link pink base", pot)
	c.patch(c.rect(Rect2(13, 13, 5, 3)), "Link pink shadow", pot)
	c.form(c.ellipse(Vector2(10, 7.5), Vector2(4.5, 1.8)), "Link pink", 1, 1)
	c.form(c.ellipse(Vector2(10, 4.5), Vector2(1.8, 1.8)), "Moonlight yellow", 1, 1)
	# The cup in front.
	c.form(Canvas.cut(c.ellipse(Vector2(23.5, 17), Vector2(2.2, 2.5)), c.ellipse(Vector2(23.5, 17), Vector2(1, 1.2))),
			"Witch white", 0, 1, -1)
	c.form(c.polygon([Vector2(16, 14), Vector2(23, 14), Vector2(22, 19), Vector2(21, 21), Vector2(18, 21),
			Vector2(17, 19)]), "Witch white", 1, 2)
	c.patch(c.rect(Rect2(17, 15, 5, 1)), "Bakery warm shadow")


func _pastries(c: Canvas) -> void:
	c.form(c.ellipse(Vector2(17.5, 14.5), Vector2(16.5, 3.8)), "Witch white", 1, 3, -1)
	_bun(c, Vector2(17, 8), Vector2(6.5, 5.5), "Bakery warm")
	_bun(c, Vector2(9, 12), Vector2(6, 4.5), "Link pink")
	_bun(c, Vector2(26, 12), Vector2(6.5, 4.5), "Bakery warm")
	_bun(c, Vector2(17.5, 14), Vector2(4, 3), "Moonlight yellow")
	c.stamp(Vector2i(15, 2), [".o.", "oBo", ".o."], {"o": "Neutral dark", "B": "Link pink base"})
	c.line([Vector2(23, 10), Vector2(25, 12)], "Bakery warm dark")
	c.line([Vector2(27, 10), Vector2(29, 12)], "Bakery warm dark")


func _bun(c: Canvas, middle: Vector2, radii: Vector2, ramp: String) -> void:
	c.form(c.ellipse(middle, radii), ramp, 2, 3)


# --- The shop --------------------------------------------------------------------------------------------------------

## The hem of his cape, from the left to the right: torn, no two teeth alike.
const HEM: PackedVector2Array = [Vector2(9, 84), Vector2(11, 91), Vector2(15, 86), Vector2(18, 94), Vector2(23, 87), Vector2(27, 90),
		Vector2(30, 84), Vector2(34, 95), Vector2(39, 88), Vector2(43, 91), Vector2(47, 86), Vector2(51, 95), Vector2(56, 88),
		Vector2(59, 92), Vector2(63, 83), Vector2(67, 93), Vector2(71, 87), Vector2(76, 92), Vector2(81, 84)]


## The giant blind spirit (Trello #158, the owner's choice): a bare, blindfolded head, calm, and one long beige cloth
## wound round him that hides his arms and ends in a torn hem over nothing: he floats. His chains are a piece of their
## own behind him ([method _spirit_chains]), so either can change without the other.
func _chained_spirit(c: Canvas) -> void:
	c.grounded = false
	# The dark inside of the cape, seen between the teeth of the hem.
	c.form(c.ellipse(Vector2(45, 85), Vector2(30, 5)), "Earth", 0, 40, -1)
	var outer: PackedVector2Array = Canvas.curve([Vector2(45, 36), Vector2(28, 39), Vector2(17, 47), Vector2(13, 60),
			Vector2(11, 75), HEM[0]])
	outer.append_array(HEM)
	outer.append_array(Canvas.curve([HEM[-1], Vector2(79, 74), Vector2(77, 60), Vector2(73, 47), Vector2(62, 39), Vector2(45, 36)]))
	var cape: PackedByteArray = c.polygon(outer)
	c.form(cape, "Earth", 0, 10, 1)
	_lit_cloth(c, cape, [Vector2(20, 60), Vector2(16, 72), Vector2(13, 88), Vector2(18, 88), Vector2(22, 76), Vector2(26, 66)])
	for fold: PackedVector2Array in [PackedVector2Array([Vector2(30, 68), Vector2(27, 78), Vector2(24, 87)]),
			PackedVector2Array([Vector2(39, 72), Vector2(38, 80), Vector2(37, 88)]),
			PackedVector2Array([Vector2(48, 76), Vector2(48, 82), Vector2(47, 90)])]:
		c.line(Canvas.curve(fold), "Earth base", cape)
	c.outline(cape)
	# The upper turn of the cloth: from the left shoulder over the chest to the right hip, and down.
	var over: PackedByteArray = Canvas.overlap(cape, c.polygon(Canvas.curve([Vector2(26, 36), Vector2(12, 48), Vector2(11, 60),
			Vector2(24, 65), Vector2(40, 71), Vector2(53, 79), Vector2(56, 93), Vector2(66, 95), Vector2(84, 90), Vector2(84, 60),
			Vector2(74, 40), Vector2(50, 34), Vector2(26, 36)])))
	c.form(over, "Earth", 0, 13, 1)
	_lit_cloth(c, over, [Vector2(28, 42), Vector2(17, 49), Vector2(14, 57), Vector2(22, 60), Vector2(38, 66), Vector2(30, 56),
			Vector2(26, 50)])
	_lit_cloth(c, over, [Vector2(40, 54), Vector2(50, 62), Vector2(58, 74), Vector2(59, 88), Vector2(62, 88), Vector2(62, 73),
			Vector2(54, 60), Vector2(45, 54)])
	for fold: PackedVector2Array in [PackedVector2Array([Vector2(31, 53), Vector2(44, 62), Vector2(54, 73), Vector2(57, 86)]),
			PackedVector2Array([Vector2(55, 54), Vector2(65, 66), Vector2(68, 78), Vector2(68, 90)]),
			PackedVector2Array([Vector2(64, 50), Vector2(72, 62), Vector2(75, 76), Vector2(75, 88)])]:
		c.line(Canvas.curve(fold), "Earth base", over)
	# The side away from the light.
	c.patch(c.polygon(Canvas.curve([Vector2(66, 40), Vector2(73, 54), Vector2(76, 68), Vector2(77, 96), Vector2(86, 96),
			Vector2(86, 40), Vector2(66, 40)])), "Earth shadow", over)
	c.outline(over)
	var collar: PackedByteArray = c.polygon(Canvas.curve([Vector2(24, 41), Vector2(33, 36), Vector2(45, 40), Vector2(57, 36),
			Vector2(66, 41), Vector2(62, 49), Vector2(45, 53), Vector2(28, 49), Vector2(24, 41)]))
	c.form(collar, "Earth", 0, 8, 1)
	c.patch(c.polygon([Vector2(29, 42), Vector2(35, 39), Vector2(45, 43), Vector2(45, 46), Vector2(33, 46)]), "Witch white light", collar)
	for x: float in [36.0, 45.0, 54.0]:
		c.line([Vector2(x, 45), Vector2(x + (45 - x) * 0.1, 50)], "Earth base", collar)
	# The bare head, held upright.
	var head: PackedByteArray = c.ellipse(Vector2(45, 23), Vector2(17, 18.5))
	c.form(head, "Witch white", 4, 8)
	var bandage: PackedByteArray = Canvas.overlap(head, c.polygon([Vector2(27, 15), Vector2(63, 16), Vector2(63, 25), Vector2(27, 25)]))
	c.form(bandage, "Bakery warm", 1, 6, 1)
	c.line([Vector2(30, 20), Vector2(44, 19), Vector2(60, 22)], "Bakery warm shadow", bandage)
	c.line([Vector2(34, 23), Vector2(52, 22)], "Bakery warm shadow", bandage)
	c.form(c.limb([Vector2(62, 19), Vector2(67, 25), Vector2(66, 34)], [2.2, 1.8, 1.0]), "Bakery warm", 1, 1)
	# Calm and nearly flat, one corner a single pixel higher.
	c.stamp(Vector2i(40, 32), [".........o", "ooooooooo."], {"o": "Witch purple dark"})


## A fold of the cape in full light.
func _lit_cloth(c: Canvas, on: PackedByteArray, points: PackedVector2Array) -> void:
	c.patch(c.polygon(Canvas.curve(points)), "Witch white light", on)


## The eight chains that hold him, fanning out from behind his shoulders and his back; far ones first and darker. His own
## drawing covers their lower ends (his left edge is at x 50 here, his top at y 116).
func _spirit_chains(c: Canvas) -> void:
	c.grounded = false
	for ends: PackedVector2Array in [PackedVector2Array([Vector2(80, 158), Vector2(56, -4)]), PackedVector2Array([Vector2(110, 158), Vector2(134, -4)]),
			PackedVector2Array([Vector2(72, 174), Vector2(-4, 92)]), PackedVector2Array([Vector2(118, 174), Vector2(194, 92)])]:
		_chain(c, [ends[0], ends[0].lerp(ends[1], 0.5) + Vector2(0, 5), ends[1]], 2)
	for ends: PackedVector2Array in [PackedVector2Array([Vector2(76, 164), Vector2(22, -4)]), PackedVector2Array([Vector2(114, 164), Vector2(168, -4)]),
			PackedVector2Array([Vector2(74, 170), Vector2(-4, 40)]), PackedVector2Array([Vector2(116, 170), Vector2(194, 40)])]:
		_chain(c, [ends[0], ends[0].lerp(ends[1], 0.5) + Vector2(0, 9), ends[1]], 3)


## One chain along a curve: links seen flat (a ring) and from the side (a bar) by turns, in [param shade] (of
## [constant CHAIN_SHADES]) with a light corner one shade up. Towards its far end it sinks into the dark, a shade at a time.
func _chain(c: Canvas, path: PackedVector2Array, shade: int) -> void:
	var line: PackedVector2Array = Canvas.curve(path)
	var length: float = 0.0
	for i: int in range(1, line.size()):
		length += line[i - 1].distance_to(line[i])
	var walked: float = 0.0
	var next: float = 0.0
	var ring: bool = true
	for i: int in range(1, line.size()):
		var step: float = line[i - 1].distance_to(line[i])
		while step > 0.0 and next <= walked + step:
			var at: Vector2 = line[i - 1].lerp(line[i], (next - walked) / step)
			var way: Vector2 = (line[i] - line[i - 1]).normalized()
			var sunk: int = 0
			for share: float in CHAIN_SINKS:
				sunk += 1 if next / length > share else 0
			var body: String = CHAIN_SHADES[maxi(shade - sunk, 0)]
			if ring:
				var turn: float = rad_to_deg(way.angle())
				var link: PackedByteArray = Canvas.cut(c.ellipse(at, Vector2(5.0, 3.6), turn), c.ellipse(at, Vector2(3.0, 1.6), turn))
				c.patch(c.grow(link), "Neutral dark")
				c.patch(link, body)
				c.patch(c.ellipse(at + Vector2(-1.5, -2.2), Vector2(2.4, 1.8)),
						CHAIN_SHADES[maxi(shade + 1 - sunk, 0)], link)
			else:
				var bar: PackedByteArray = c.limb([at - way * 3.0, at + way * 3.0], [1.1, 1.1])
				c.patch(c.grow(bar), "Neutral dark")
				c.patch(bar, body)
			next += 6.0
			ring = not ring
		walked += step


## The lightly infected chains: veins find no hold on links this thin, so the red creeps over a few links of the chain on
## the left, up and down from its growth.
func _links_red(red: Canvas, clean: Canvas) -> void:
	var near: PackedByteArray = Canvas.cut(red.ellipse(Vector2(41, 122), Vector2(24, 9), 54.0), red.grow(red.drawn()))
	for i: int in near.size():
		var at := Vector2i(i % clean.size.x, i / clean.size.x)
		var pixel: Color = clean.image.get_pixelv(at)
		if near[i] == 1 and pixel.a8 > 0 and pixel != clean.colour("Neutral dark"):
			red.dot(at.x, at.y, "Parasite red " + ("base" if pixel == clean.colour("Neutral light") else "shadow"))
