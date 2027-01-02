extends SceneTree
## Draws the night street of the main menu (features/main_menu/street/menu_street.tscn), one PNG per piece, at true size (shown at 4
## screen pixels per pixel, like the UI). Everything is drawn in the pixels of one 480x270 picture, x 240 being the middle
## of the screen and y 270 its bottom; each piece is a rectangle cut out of it ([constant PIECES]), so its place in the
## scene is that rectangle's corner. Run tools/art/street/build.sh, which also makes the .pxo files and installs them.
##   $GODOT --headless --path . -s tools/art/street/draw_street.gd -- <folder outside assets/art>      # STREET_DRAWN

const Palette := preload("res://tools/art/art_palette.gd")

## Piece -> the part of the picture it covers, in pixels of one frame.
const PIECES: Dictionary[String, Rect2i] = {
	"stars": Rect2i(0, -270, 480, 270),
	"dusk": Rect2i(0, 60, 480, 154),
	"moon": Rect2i(396, 8, 68, 68),
	"houses_far": Rect2i(0, 104, 480, 110),
	"houses_near": Rect2i(-240, 92, 960, 122),
	"ground": Rect2i(0, 214, 240, 56),
	"ground_lit": Rect2i(180, 214, 300, 56),
	"bakery": Rect2i(188, 30, 216, 190),
	"window_flicker": Rect2i(219, 142, 42, 30),
	"chimney_smoke": Rect2i(322, -22, 48, 56),
	"lamp": Rect2i(402, 122, 24, 106),
	"lamp_halo": Rect2i(374, 102, 80, 80),
}
const FRAMES: Dictionary[String, int] = {"window_flicker": 3, "chimney_smoke": 8}
const STREET_Y := 214
## Rows of the ground: height and width of a stone. Every width goes into the 240 pixels of the repeating piece.
const STONES: Array[Vector2i] = [Vector2i(5, 24), Vector2i(6, 12), Vector2i(7, 15), Vector2i(8, 16), Vector2i(9, 20), Vector2i(11, 24), Vector2i(12, 30)]

var _palette := Palette.new()
var _image: Image
var _origin: Vector2i


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("STREET_FAILED: give a folder")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(args[0])
	for piece: String in PIECES:
		var frames: int = FRAMES.get(piece, 1)
		var size: Vector2i = PIECES[piece].size
		var strip := Image.create_empty(size.x * frames, size.y, false, Image.FORMAT_RGBA8)
		for frame: int in frames:
			_image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
			_origin = PIECES[piece].position
			call("_draw_" + piece, frame)
			strip.blit_rect(_image, Rect2i(Vector2i.ZERO, size), Vector2i(size.x * frame, 0))
			_image.save_png("%s/%s_%d.png" % [args[0], piece, frame + 1])
		strip.save_png("%s/%s.png" % [args[0], piece])
	print("STREET_DRAWN")
	quit()


#region Brushes
func _rect(colour: String, x: int, y: int, width: int, height: int) -> void:
	_image.fill_rect(Rect2i(Vector2i(x, y) - _origin, Vector2i(width, height)), _palette.named(colour))


func _disc(colour: String, x: int, y: int, radius: int) -> void:
	for row: int in range(-radius, radius + 1):
		var half: int = roundi(sqrt(radius * radius - row * row))
		_rect(colour, x - half, y + row, half * 2 + 1, 1)


## Pixels by hand: one letter per pixel, "." is clear.
func _stamp(x: int, y: int, rows: Array[String], key: Dictionary[String, String]) -> void:
	for row: int in rows.size():
		for column: int in rows[row].length():
			if rows[row][column] != ".":
				_rect(key[rows[row][column]], x + column, y + row, 1, 1)


## The same number for the same place every time, 0 to 1.
static func _chance(a: int, b: int, salt: int = 0) -> float:
	return float(hash(Vector3i(a, b, salt)) % 1000) / 1000.0
#endregion


#region Sky
func _draw_stars(_frame: int) -> void:
	_rect("Neutral dark", 0, -270, 480, 270)
	for i: int in 120:
		var x: int = 4 + int(_chance(i, 1) * 470.0)
		var y: int = -266 + int(_chance(i, 2) * 260.0)
		if i % 15 == 0:
			_rect("Witch white dark", x - 1, y, 3, 1)
			_rect("Witch white dark", x, y - 1, 1, 3)
			_rect("Witch white light", x, y, 1, 1)
		else:
			_rect(["Neutral base", "Neutral shadow", "Witch white dark"][i % 3], x, y, 1, 1)


## The sky grows lighter towards the roofs in flat steps, each ending in a row of flat clouds.
func _draw_dusk(_frame: int) -> void:
	_cloud_bank("Dungeon cold dark", 84, 9.0, 3)
	_cloud_bank("Witch purple dark", 122, 8.0, 5)


func _cloud_bank(colour: String, y: int, height: float, waves: int) -> void:
	for x: int in 480:
		var t: float = TAU * x / 480.0
		var bump: float = absf(sin(t * waves * 0.5)) + 0.5 * absf(sin(t * (waves + 2)))
		var top: int = y - int(round(bump * height / 3.0)) * 3
		_rect(colour, x, top, 1, STREET_Y - top)


func _draw_moon(_frame: int) -> void:
	_disc("Dungeon cold dark", 430, 42, 32)
	_disc("Dungeon cold shadow", 430, 42, 26)
	_disc("Moonlight yellow base", 430, 42, 20)
	for row: int in range(-20, 21):
		for column: int in range(-20, 21):
			if column * column + row * row <= 400 and (column + 4) * (column + 4) + (row + 4) * (row + 4) <= 330:
				_rect("Moonlight yellow light", 430 + column, 42 + row, 1, 1)
	for crater: Vector3i in [Vector3i(437, 47, 5), Vector3i(423, 35, 3), Vector3i(421, 50, 2), Vector3i(436, 31, 2)]:
		_disc("Moonlight yellow shadow", crater.x, crater.y, crater.z)
		_disc("Moonlight yellow base", crater.x + 1, crater.y + 1, crater.z - 1)
#endregion


#region Houses
func _draw_houses_far(_frame: int) -> void:
	# The last one goes on over the edge into the first: the row repeats.
	for house: Vector3i in [Vector3i(-14, 150, 50), Vector3i(40, 138, 46), Vector3i(90, 154, 60), Vector3i(154, 142, 42), Vector3i(200, 152, 58),
			Vector3i(262, 136, 44), Vector3i(310, 150, 56), Vector3i(370, 140, 48), Vector3i(422, 154, 40), Vector3i(466, 150, 50)]:
		_house(house, "Dungeon cold dark", "", "Neutral dark", house.x == -14 or house.x == 466)


func _draw_houses_near(_frame: int) -> void:
	for house: Vector3i in [Vector3i(-232, 148, 66), Vector3i(-158, 136, 56), Vector3i(-96, 150, 70), Vector3i(-18, 142, 62), Vector3i(50, 132, 58),
			Vector3i(114, 148, 66), Vector3i(186, 140, 60), Vector3i(330, 146, 62), Vector3i(398, 136, 60), Vector3i(464, 148, 68), Vector3i(538, 138, 58),
			Vector3i(602, 150, 64), Vector3i(670, 142, 46)]:
		_house(house, "Dungeon cold shadow", "Dungeon cold base", "Dungeon cold dark", false)


## A gabled house: left edge, height of its eaves and width. Without [param light] it is only an outline far away.
func _house(house: Vector3i, wall: String, light: String, dark: String, plain: bool) -> void:
	var x: int = house.x
	var eaves: int = house.y
	var width: int = house.z
	var near: bool = not light.is_empty()
	_rect(wall, x, eaves, width, STREET_Y - eaves)
	# The roof: two rows per step, so it is as steep as wide; its left slope catches the moon.
	var steps: int = width / 2 + 3
	var rows: int = int(steps * 0.72)
	if _chance(x, 7) > 0.4:
		_rect(wall, x + width - 16, eaves - rows + 4, 7, rows - 4)
		if near:
			_rect(light, x + width - 17, eaves - rows + 3, 9, 2)
			_rect(dark, x + width - 11, eaves - rows + 5, 2, rows - 8)
	for row: int in rows:
		var inset: int = int(row / 0.72)
		_rect(dark if near else wall, x - 3 + inset, eaves - row, width + 6 - inset * 2, 1)
		if near:
			_rect(light, x - 3 + inset, eaves - row, 2, 1)
			if row % 5 == 4:
				_rect(wall, x + 1 + inset, eaves - row, maxi(width - 4 - inset * 2, 0), 1)
	if near:
		_rect(light, x, eaves + 1, 2, STREET_Y - eaves - 1)
		_rect(dark, x + width - 6, eaves + 1, 6, STREET_Y - eaves - 1)
		_rect("Neutral dark", x + width - 1, eaves + 1, 1, STREET_Y - eaves - 1)
		_rect(dark, x + 2, eaves + 1, width - 8, 2)
	if plain:
		return
	var columns: int = (width - 12) / 15
	var first: int = x + (width - (6 if near else 0) - (columns * 15 - 8)) / 2
	var door: int = int(_chance(x, 9) * columns) if near else -1
	for floor_index: int in 4:
		var y: int = eaves + 9 + floor_index * 20
		if y + 12 > STREET_Y - 12:
			break
		for i: int in columns:
			if i != door or y + 32 < STREET_Y - 12:
				_window(first + i * 15, y, near, _chance(x + i * 31, floor_index) > (0.86 if near else 0.9))
	if near:
		var at: int = first + door * 15 - 2
		_rect("Dungeon cold dark", at, STREET_Y - 20, 11, 20)
		_rect("Neutral dark", at + 1, STREET_Y - 19, 9, 19)
		_rect("Dungeon cold dark", at + 2, STREET_Y - 18, 6, 18)
		_rect("Dungeon cold base", at - 1, STREET_Y - 2, 13, 2)


func _window(x: int, y: int, near: bool, lit: bool) -> void:
	if not near:
		_rect("Moonlight yellow dark" if lit else "Neutral dark", x + 1, y, 5, 7)
		return
	_rect("Dungeon cold dark", x - 1, y - 1, 9, 12)
	_rect("Moonlight yellow shadow" if lit else "Neutral dark", x, y, 7, 10)
	if lit:
		_rect("Moonlight yellow base", x, y, 7, 3)
	else:
		_rect("Dungeon cold shadow", x, y, 2, 2)
	_rect("Dungeon cold dark", x + 3, y, 1, 10)
	_rect("Dungeon cold dark", x, y + 5, 7, 1)
	_rect("Dungeon cold base", x - 1, y + 11, 9, 1)
#endregion


#region Ground
func _draw_ground(_frame: int) -> void:
	_stones(0, 240, false)


## The same stones in the light of the windows and of the lamp; whole stones are lit, in hard steps.
func _draw_ground_lit(_frame: int) -> void:
	_stones(180, 480, true)


func _stones(from: int, to: int, lit: bool) -> void:
	_kerb(from, to, lit)
	var y: int = STREET_Y + 4
	for row: int in STONES.size():
		var stone: Vector2i = STONES[row]
		var shift: int = stone.x / 2 if row % 2 == 1 else 0
		var first: int = floori(float(from - shift) / stone.y) - 1
		for i: int in range(first, (to - from) / stone.y + first + 3):
			var x: int = i * stone.y + shift
			var level: int = _light_at(x + stone.y / 2, y + stone.x / 2) if lit else 0
			if lit and level == 0:
				continue
			# The same stone on every repeat.
			var luck: float = _chance(posmod(i, 240 / stone.y), row, 3)
			_stone(Rect2i(x, y, stone.y, stone.x), level, luck, Vector2i(from, to))
		y += stone.x


func _kerb(from: int, to: int, lit: bool) -> void:
	for x: int in range(from, to, 4):
		var level: int = _light_at(x, STREET_Y + 6) if lit else 0
		if lit and level == 0:
			continue
		var ramp: String = ["Dungeon cold", "Earth", "Bakery warm"][level]
		_rect(ramp + " base", x, STREET_Y, 4, 1)
		_rect(ramp + " shadow", x, STREET_Y + 1, 4, 2)
		_rect("Neutral dark", x, STREET_Y + 3, 4, 1)


func _stone(at: Rect2i, level: int, luck: float, within: Vector2i) -> void:
	var ramp: String = ["Dungeon cold", "Earth", "Bakery warm"][level]
	var face: String = ramp + (" dark" if luck < 0.22 else " shadow")
	var edge: String = ramp + (" shadow" if luck < 0.22 else " base")
	for y: int in range(at.position.y, at.end.y):
		for x: int in range(maxi(at.position.x, within.x), mini(at.end.x, within.y)):
			var in_x: int = x - at.position.x
			var in_y: int = y - at.position.y
			var corner: bool = (in_x == 0 or in_x == at.size.x - 2) and (in_y == 0 or in_y == at.size.y - 2)
			var colour: String = face
			if in_x == at.size.x - 1 or in_y == at.size.y - 1 or corner:
				colour = "Neutral dark"
			elif in_y == 0 and in_x < at.size.x - 4:
				colour = edge
			elif in_x == 0 and in_y < at.size.y - 3:
				colour = edge
			elif in_y == at.size.y - 2:
				colour = ramp + " dark"
			_rect(colour, x, y, 1, 1)


## 0 dark, 1 at the edge of the light, 2 in it.
func _light_at(x: int, y: int) -> int:
	var level: int = 0
	for pool: Array in [[Vector2(297, 216), Vector2(104, 42)], [Vector2(414, 226), Vector2(46, 20)]]:
		var far: float = ((Vector2(x, y) - (pool[0] as Vector2)) / (pool[1] as Vector2)).length()
		level = maxi(level, 2 if far < 0.66 else 1 if far < 1.0 else 0)
	return level
#endregion


#region Bakery
func _draw_bakery(_frame: int) -> void:
	_chimney()
	_walls()
	_roof()
	_sign()
	for x: int in [219, 331]:
		_shop_window(x)
	_awning()
	_door()
	_plants()


func _chimney() -> void:
	_rect("Neutral dark", 334, 36, 24, 44)
	_rect("Bakery warm shadow", 335, 38, 22, 42)
	_rect("Bakery warm base", 335, 38, 3, 42)
	_rect("Bakery warm dark", 351, 38, 6, 42)
	for row: int in 9:
		_rect("Bakery warm dark", 335, 43 + row * 4, 22, 1)
		for x: int in [340, 347, 354]:
			_rect("Bakery warm dark", x + (3 if row % 2 == 1 else 0), 40 + row * 4, 1, 3)
	_rect("Neutral dark", 331, 32, 30, 7)
	_rect("Earth base", 332, 33, 28, 5)
	_rect("Earth light", 332, 33, 26, 1)
	_rect("Earth shadow", 332, 36, 28, 2)


func _walls() -> void:
	_rect("Neutral dark", 207, 98, 180, 118)
	_rect("Bakery warm shadow", 209, 98, 176, 117)
	# A few bricks show in the plaster, never an even wall of them.
	for row: int in 22:
		for i: int in 16:
			var x: int = 211 + i * 11 + (5 if row % 2 == 1 else 0)
			if _chance(i, row, 11) < 0.34 and x + 10 < 376:
				var y: int = 102 + row * 5
				_rect("Bakery warm dark", x, y + 4, 10, 1)
				_rect("Bakery warm dark", x + 9, y, 1, 4)
				if _chance(i, row, 12) < 0.4:
					_rect("Bakery warm base", x, y, 8, 1)
	# Corner beams, light on the left, dark on the right.
	_rect("Bakery warm base", 209, 98, 3, 117)
	_rect("Bakery warm dark", 375, 98, 10, 117)
	# The foot of the wall is stone.
	_rect("Neutral dark", 208, 203, 178, 1)
	_rect("Earth shadow", 209, 204, 176, 11)
	for i: int in 11:
		_rect("Earth base", 209 + i * 16, 204, 13, 1)
		_rect("Earth dark", 224 + i * 16, 204, 1, 11)
	_rect("Earth dark", 209, 213, 176, 2)


func _roof() -> void:
	for row: int in 48:
		_rect("Neutral dark", 191 + row, 99 - row, 212 - row * 2, 1)
	for row: int in 47:
		var left: int = 193 + row
		var width: int = 208 - row * 2
		var y: int = 97 - row
		_rect("Witch purple shadow", left, y, width, 1)
		if row % 7 == 0:
			_rect("Witch purple dark", left, y, width, 1)
		elif row % 7 < 6:
			# Shingles: their gaps stand between those of the row below.
			for x: int in range(200, 400, 10):
				var gap: int = x + (5 if (row / 7) % 2 == 1 else 0)
				if gap > left + 2 and gap < left + width - 2:
					_rect("Witch purple dark", gap, y, 1, 1)
					if row % 7 == 5 and _chance(x, row / 7, 21) < 0.45 and gap + 8 < left + width:
						_rect("Witch purple base", gap + 2, y, 6, 1)
		_rect("Witch purple base", left, y, 5, 1)
		_rect("Witch purple light", left, y, 2, 1)
		_rect("Witch purple dark", left + width - 7, y, 7, 1)
	# The ridge beam on top and the board along the eaves.
	_rect("Neutral dark", 236, 49, 122, 5)
	_rect("Witch purple base", 237, 50, 120, 3)
	_rect("Witch purple light", 237, 50, 112, 1)
	_rect("Neutral dark", 189, 97, 216, 6)
	_rect("Bakery warm base", 190, 98, 214, 2)
	_rect("Bakery warm shadow", 190, 100, 214, 2)
	_rect("Bakery warm light", 190, 98, 190, 1)
	# The round window under the roof.
	_disc("Neutral dark", 296, 76, 14)
	_disc("Bakery warm base", 296, 76, 13)
	_disc("Bakery warm shadow", 297, 77, 12)
	_disc("Neutral dark", 296, 76, 11)
	_disc("Moonlight yellow base", 296, 76, 10)
	for row: int in range(-10, 1):
		var half: int = int(sqrt(100 - row * row))
		_rect("Moonlight yellow light", 296 - half, 76 + row, maxi(half + row / 2, 1), 1)
	_rect("Bakery warm dark", 295, 66, 2, 21)
	_rect("Bakery warm dark", 286, 75, 21, 2)


func _sign() -> void:
	_rect("Neutral dark", 242, 101, 2, 6)
	_rect("Neutral dark", 350, 101, 2, 6)
	_rect("Neutral dark", 235, 105, 124, 20)
	_rect("Bakery warm light", 236, 106, 122, 18)
	_rect("Bakery warm base", 236, 120, 122, 4)
	_rect("Bakery warm base", 355, 106, 3, 18)
	_rect("Bakery warm shadow", 236, 123, 122, 1)
	for x: int in [239, 352]:
		_rect("Bakery warm dark", x, 109, 2, 2)


func _shop_window(x: int) -> void:
	_rect("Neutral dark", x - 4, 138, 50, 50)
	_rect("Bakery warm base", x - 3, 138, 48, 48)
	_rect("Bakery warm shadow", x + 42, 138, 3, 48)
	_rect("Neutral dark", x - 1, 140, 44, 44)
	_panes(x, 142, 0)
	_rect("Moonlight yellow shadow", x, 172, 42, 11)
	# What is baked today, on the shelf inside.
	_rect("Bakery warm dark", x, 181, 42, 2)
	var bread: Array[String] = [".bbbbbb.", "bccmmmbb", "bmmbmbmb", "bbbbbbbb"]
	var cake: Array[String] = ["...r...", "..www..", ".qwwwq.", "qqqqqqQ", "zqqqqQQ", "zqqqqQQ"]
	var key: Dictionary[String, String] = {"b": "Bakery warm shadow", "c": "Bakery warm light", "m": "Bakery warm base", "r": "Parasite red base",
			"w": "Witch white light", "q": "Link pink base", "z": "Link pink light", "Q": "Link pink shadow"}
	_stamp(x + 3, 177, bread, key)
	_stamp(x + 13, 177, bread, key)
	_stamp(x + 8, 173, bread, key)
	_stamp(x + 25, 175, cake, key)
	_stamp(x + 34, 177, [".ccc.", "cmmmb", "cmmmb", ".bbb."] as Array[String], key)
	_rect("Bakery warm dark", x + 20, 142, 2, 41)
	# The flower box below.
	_rect("Neutral dark", x - 5, 186, 52, 9)
	_rect("Bakery warm base", x - 4, 187, 50, 2)
	_rect("Bakery warm shadow", x - 4, 189, 50, 5)
	_rect("Bakery warm dark", x - 4, 193, 50, 1)
	for i: int in 12:
		_rect("Moss shadow", x - 3 + i * 4, 184 + i % 2, 4, 3)
		_rect("Moss base", x - 3 + i * 4, 184 + i % 2, 2, 1)
	for i: int in 5:
		_rect("Link pink base", x + 1 + i * 9, 182 + (i * 2) % 3, 3, 2)
		_rect("Link pink light", x + 1 + i * 9, 182 + (i * 2) % 3, 1, 1)


## The warm light in the panes; [param shade] moves it a little, as candles do.
func _panes(x: int, y: int, shade: int) -> void:
	_rect("Moonlight yellow base", x, y, 42, 30)
	_rect("Moonlight yellow light", x, y, 42, [12, 9, 14][shade])
	for i: int in 4:
		_rect("Moonlight yellow light", x + 4 + i * 11, y + [12, 9, 14][shade], [5, 7, 4][shade], 3)
	_rect("Moonlight yellow shadow", x, y + [27, 25, 28][shade], 42, 30 - [27, 25, 28][shade])
	# A lamp hangs inside each half.
	for middle: int in [x + 10, x + 32]:
		_rect("Bakery warm dark", middle, y, 1, 7)
		_rect("Bakery warm shadow", middle - 3, y + 7, 7, 2)
		_rect("Witch white light", middle - 2, y + 9, 5, [2, 2, 3][shade])
	_rect("Bakery warm dark", x + 20, y, 2, 30)
	_rect("Bakery warm dark", x, y + 17, 42, 1)


func _draw_window_flicker(frame: int) -> void:
	_panes(219, 142, frame)


func _awning() -> void:
	_rect("Neutral dark", 208, 125, 178, 2)
	for i: int in 22:
		var x: int = 209 + i * 8
		var pink: bool = i % 2 == 0
		var length: int = 13
		_rect("Neutral dark", x - 1, 127, 10, length + 1)
		_rect("Link pink base" if pink else "Witch white light", x, 127, 8, length - 1)
		_rect("Link pink light" if pink else "Witch white light", x, 127, 8, 2)
		_rect("Link pink shadow" if pink else "Witch white shadow", x, 127 + length - 4, 8, 3)
		_rect("Link pink shadow" if pink else "Witch white shadow", x + 1, 127 + length - 1, 6, 1)
		_rect("Neutral dark", x + 1, 127 + length, 6, 1)
	# Its shadow on the wall between the windows.
	for x: int in range(266, 328):
		_rect("Bakery warm dark", x, 141, 1, 3)


func _door() -> void:
	_rect("Neutral dark", 274, 144, 46, 72)
	_rect("Bakery warm base", 275, 145, 44, 70)
	_rect("Bakery warm shadow", 316, 145, 3, 70)
	_rect("Neutral dark", 278, 148, 38, 67)
	_rect("Bakery warm shadow", 280, 150, 34, 65)
	_rect("Bakery warm base", 280, 150, 2, 65)
	_rect("Bakery warm dark", 310, 150, 4, 65)
	for x: int in [289, 298, 306]:
		_rect("Bakery warm dark", x, 182, 1, 33)
	_rect("Neutral dark", 285, 155, 24, 24)
	_rect("Moonlight yellow base", 287, 157, 20, 20)
	_rect("Moonlight yellow light", 287, 157, 20, 7)
	_rect("Bakery warm dark", 296, 157, 2, 20)
	_rect("Bakery warm dark", 287, 166, 20, 2)
	_rect("Moonlight yellow shadow", 306, 188, 3, 4)
	_rect("Moonlight yellow light", 306, 188, 1, 1)
	# The step.
	_rect("Neutral dark", 270, 212, 54, 8)
	_rect("Earth light", 271, 213, 52, 1)
	_rect("Earth base", 271, 214, 52, 3)
	_rect("Earth shadow", 271, 217, 52, 2)


## Moss climbing the right corner and a pot on each side of the door.
func _plants() -> void:
	for i: int in 16:
		var y: int = 208 - i * 4
		var reach: int = 11 - i / 2 + int(_chance(i, 31) * 4.0)
		for leaf: int in maxi(reach / 3, 1):
			var x: int = 382 - leaf * 3 - i % 2
			var low: int = y + int(_chance(i, leaf, 33) * 3.0)
			_rect("Moss dark", x - 1, low, 5, 4)
			_rect("Moss shadow", x, low, 3, 3)
			if _chance(i, leaf, 32) < 0.55:
				_rect("Moss base", x, low, 2, 1)
	for x: int in [263, 323]:
		_disc("Neutral dark", x + 4, 199, 7)
		_disc("Moss shadow", x + 4, 199, 6)
		for leaf: Vector2i in [Vector2i(0, 195), Vector2i(3, 193), Vector2i(1, 199), Vector2i(5, 197)]:
			_rect("Moss base", x + leaf.x, leaf.y, 3, 2)
			_rect("Moss light", x + leaf.x, leaf.y, 1, 1)
		_rect("Neutral dark", x - 1, 204, 11, 12)
		_rect("Bakery warm base", x, 205, 9, 2)
		_rect("Bakery warm shadow", x, 207, 9, 8)
		_rect("Bakery warm base", x, 207, 2, 8)
		_rect("Bakery warm dark", x + 7, 207, 2, 8)


func _draw_chimney_smoke(frame: int) -> void:
	# Four puffs, each two frames behind the next; they rise, grow, drift to the right and thin out.
	for i: int in 4:
		var age: float = fposmod(frame / 8.0 + i, 4.0) / 4.0
		var x: int = 345 + int(round(sin(age * 5.0) * 5.0 + age * 8.0))
		var y: int = 32 - int(age * 44.0)
		var radius: int = int(round(lerpf(3.0, 8.0, minf(age * 1.6, 1.0)) * (1.0 if age < 0.7 else (1.0 - age) / 0.3)))
		if radius < 1:
			continue
		_disc("Neutral shadow", x, y, radius)
		if radius > 2:
			_disc("Neutral base", x - 1, y - 1, radius - 2)
		if radius > 4:
			_disc("Neutral light", x - 2, y - 2, radius - 5)
#endregion


#region Lamp
func _draw_lamp(_frame: int) -> void:
	_rect("Neutral dark", 411, 150, 6, 74)
	_rect("Dungeon cold shadow", 412, 150, 4, 74)
	_rect("Dungeon cold base", 412, 150, 1, 74)
	_rect("Dungeon cold dark", 415, 150, 1, 74)
	for y: int in [158, 196]:
		_rect("Neutral dark", 410, y, 8, 4)
		_rect("Dungeon cold base", 411, y + 1, 5, 1)
		_rect("Dungeon cold shadow", 411, y + 2, 6, 1)
	_rect("Neutral dark", 407, 219, 14, 8)
	_rect("Dungeon cold shadow", 408, 220, 12, 6)
	_rect("Dungeon cold base", 408, 220, 10, 1)
	_rect("Dungeon cold dark", 408, 224, 12, 2)
	# The lantern: a roof, four panes narrowing downwards, a foot.
	_rect("Neutral dark", 412, 122, 4, 4)
	for row: int in 5:
		_rect("Neutral dark", 409 - row, 125 + row, 10 + row * 2, 1)
		_rect("Dungeon cold shadow", 410 - row, 125 + row, 8 + row * 2, 1)
		_rect("Dungeon cold base", 410 - row, 125 + row, 3, 1)
	_rect("Neutral dark", 403, 130, 22, 2)
	for row: int in 16:
		var inset: int = row / 5
		_rect("Neutral dark", 404 + inset, 132 + row, 20 - inset * 2, 1)
		_rect("Moonlight yellow shadow", 405 + inset, 132 + row, 18 - inset * 2, 1)
		if row > 1 and row < 14:
			_rect("Moonlight yellow base", 407 + inset, 132 + row, 14 - inset * 2, 1)
		if row > 3 and row < 13:
			_rect("Moonlight yellow light", 410, 132 + row, 8 - inset, 1)
	_rect("Neutral dark", 407, 148, 14, 3)
	_rect("Dungeon cold base", 408, 149, 10, 1)


func _draw_lamp_halo(_frame: int) -> void:
	var middle := Vector2i(414, 140)
	for y: int in range(-40, 41):
		for x: int in range(-40, 41):
			var far: float = Vector2(x, y).length()
			var alpha: float = 0.3 if far < 19.0 else 0.18 if far < 28.0 else 0.08 if far < 38.0 else 0.0
			var at: Vector2i = middle + Vector2i(x, y) - _origin
			if alpha > 0.0 and Rect2i(Vector2i.ZERO, _image.get_size()).has_point(at):
				_image.set_pixelv(at, Color(_palette.named("Moonlight yellow shadow"), alpha))
#endregion
