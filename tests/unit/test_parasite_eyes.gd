extends GutTest
## The parasite's eyes on the scenery: where the data says they are (SceneryArt.eyes) and the mesh that makes them blink
## (ParasiteEyes).

const ParasiteEye := preload("res://tools/art/scenery/parasite_eye.gd")
const DATA_DIR := "res://data/dungeon"


func _arts(dir: String) -> Array[SceneryArt]:
	var arts: Array[SceneryArt] = []
	for file: String in DirAccess.get_files_at(dir):
		if file.get_extension() == "tres" and FileAccess.get_file_as_string(dir.path_join(file)).contains("script_class=\"SceneryArt\""):
			arts.append(load(dir.path_join(file)))
	for folder: String in DirAccess.get_directories_at(dir):
		arts.append_array(_arts(dir.path_join(folder)))
	return arts


## A drawing of 40x30 pixels with one eye when heavily infected.
func _art(eye: Vector3i) -> SceneryArt:
	var art := SceneryArt.new()
	art.texture = ImageTexture.create_from_image(Image.create_empty(40, 30, false, Image.FORMAT_RGBA8))
	art.infected_2 = ImageTexture.create_from_image(Image.create_empty(40, 30, false, Image.FORMAT_RGBA8))
	art.eyes = [eye]
	return art


## How many pixels touching the eye's outline are not the parasite's red.
func _not_red_round(image: Image, eye: Vector3i) -> int:
	var reds: Array[int] = []
	var palette := ParasiteEye.Canvas.ArtPalette.new()
	for shade: String in ["dark", "shadow", "base", "light"]:
		reds.append(palette.named("Parasite red " + shade).to_rgba32())
	var rows: PackedStringArray = ParasiteEye.rows(eye.z)
	var size: int = rows.size()
	var is_eye: Callable = func(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < size and y < size and rows[y][x] != "."
	var wrong: int = 0
	for y: int in range(-1, size + 1):
		for x: int in range(-1, size + 1):
			var touches: bool = is_eye.call(x - 1, y) or is_eye.call(x + 1, y) or is_eye.call(x, y - 1) or is_eye.call(x, y + 1)
			if is_eye.call(x, y) or not touches:
				continue
			var at: Vector2i = Vector2i(eye.x, eye.y) - Vector2i.ONE * (size / 2) + Vector2i(x, y)
			if not Rect2i(Vector2i.ZERO, image.get_size()).has_point(at) or not image.get_pixelv(at).to_rgba32() in reds:
				wrong += 1
	return wrong


func _box(node: MeshInstance3D) -> AABB:
	return node.mesh.get_aabb()


## Fails for a redrawn piece whose eyes moved: run tools/art/scenery/write_eyes.gd.
func test_every_eye_of_the_data_is_on_its_drawing() -> void:
	var eyed: int = 0
	for art: SceneryArt in _arts(DATA_DIR):
		if art.eyes.is_empty():
			continue
		eyed += 1
		assert_false(art.is_placeholder(), "%s has a drawing" % art.id)
		var image: Image = Image.load_from_file(ProjectSettings.globalize_path(art.eyed_texture().resource_path))
		image.convert(Image.FORMAT_RGBA8)
		var found: Array[Vector3i] = ParasiteEye.find(image)
		for eye: Vector3i in art.eyes:
			assert_has(found, eye, "%s: the exact eye is at %s" % [art.id, eye])
			assert_eq(_not_red_round(image, eye), 0, "%s: red all round the eye at %s" % [art.id, eye])
	assert_gt(eyed, 0)


## Every property of [param holder] that is a drawing, but for ground shadows.
func _held_arts(holder: Object) -> Array[SceneryArt]:
	var arts: Array[SceneryArt] = []
	for property: Dictionary in holder.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.type == TYPE_OBJECT:
			var art := holder.get(property.name) as SceneryArt
			if art != null and not String(art.id).begins_with("shadow"):
				arts.append(art)
	return arts


## Owner's rule: whatever the witch can use, and every gate, is always free of the parasite.
func test_nothing_the_witch_can_use_is_ever_infected() -> void:
	var usable: Array[SceneryArt] = []
	var holders: Array[Object] = [GatheringSpot.new(), Centrepiece.new(), SacrificialWell.new(), Pentagram.new()]
	for biome_file: String in DirAccess.get_files_at("res://data/dungeon/biomes"):
		var biome := load("res://data/dungeon/biomes".path_join(biome_file)) as DungeonBiome
		if biome != null:
			holders.append(biome.gates)
	for holder: Object in holders:
		var arts: Array[SceneryArt] = _held_arts(holder)
		assert_gt(arts.size(), 0, "%s has drawings" % holder)
		usable.append_array(arts)
		if holder is Node:
			(holder as Node).free()
	for art: SceneryArt in usable:
		assert_true(art.usable, "%s is marked usable" % art.id)
	for art: SceneryArt in _arts(DATA_DIR):
		if art.usable:
			assert_null(art.infected_1, "%s has no infected drawing" % art.id)
			assert_null(art.infected_2, "%s has no infected drawing" % art.id)
			assert_eq(art.eyes.size(), 0, "%s has no eye" % art.id)


func test_something_usable_stays_clean_whatever_it_holds() -> void:
	var art: SceneryArt = _art(Vector3i(20, 10, 0))
	art.usable = true
	assert_eq(art.texture_at(InfectionPick.HEAVY), art.texture)
	assert_eq(art.eyes_at(InfectionPick.HEAVY).size(), 0)


func test_the_game_and_the_art_tools_agree_on_the_sizes() -> void:
	assert_eq(ParasiteEyes.SIZES, ParasiteEye.SIZES)
	var sheet: Texture2D = (load(ParasiteEyeSettings.PATH) as ParasiteEyeSettings).sheet
	assert_eq(sheet.get_size(), Vector2.ONE * ParasiteEyes.SHEET)


func test_only_the_drawing_with_the_eye_blinks() -> void:
	var art: SceneryArt = _art(Vector3i(20, 10, 0))
	assert_eq(art.eyes_at(InfectionPick.CLEAN).size(), 0)
	assert_eq(art.eyes_at(InfectionPick.LIGHT).size(), 0)
	assert_eq(art.eyes_at(InfectionPick.HEAVY).size(), 1)
	assert_null(ParasiteEyes.for_drawing(art, InfectionPick.LIGHT, 1.0))
	art.infected_2 = null
	assert_eq(art.eyes_at(InfectionPick.CLEAN).size(), 1, "a growth is the parasite itself")


func test_an_eye_lies_on_its_pixels() -> void:
	var eyes: MeshInstance3D = autofree(ParasiteEyes.for_drawing(_art(Vector3i(20, 10, 0)), InfectionPick.HEAVY, 1.0))
	# 9 pixels round the middle of pixel (20, 10) of a drawing standing on its middle.
	var box: AABB = _box(eyes)
	assert_almost_eq(box.position * 32.0, Vector3(-4, 15, box.position.z * 32.0), Vector3.ONE * 0.001)
	assert_almost_eq(box.size * 32.0, Vector3(9, 9, 0), Vector3.ONE * 0.001)
	assert_gt(box.position.z, 0.0, "before the drawing")


func test_a_sunk_drawing_cuts_its_eye() -> void:
	var art: SceneryArt = _art(Vector3i(20, 20, 0))
	var pixel: float = 1.0 / 32.0
	var eyes := ParasiteEyes.new()
	# The eye fills the rows 16 to 24; those from 20 on are in the ground.
	eyes.add(art, InfectionPick.HEAVY, Vector3.ZERO, Vector3.RIGHT * pixel, Vector3.DOWN * pixel, Rect2(0, 0, 40, 20),
			Color.WHITE, 1.0, Vector2.ZERO)
	var cut: MeshInstance3D = autofree(eyes.finish())
	assert_almost_eq(_box(cut).size.y * 32.0, 4.0, 0.001)
	eyes = ParasiteEyes.new()
	eyes.add(art, InfectionPick.HEAVY, Vector3.ZERO, Vector3.RIGHT * pixel, Vector3.DOWN * pixel, Rect2(0, 0, 40, 12),
			Color.WHITE, 1.0, Vector2.ZERO)
	assert_null(eyes.finish(), "wholly in the ground")


func test_a_growth_of_the_boss_room_never_hides_something_usable() -> void:
	var thing: Node3D = autofree(Node3D.new())
	thing.position = Vector3(3, 0, 4)
	var size := Vector2(1.4, 1.1)
	assert_true(BossGloom.hides(Vector2(3, 4), size, thing, 1.0), "on it")
	assert_true(BossGloom.hides(Vector2(3, 5.9), size, thing, 1.0), "before it, over its foot")
	assert_false(BossGloom.hides(Vector2(3, 6.2), size, thing, 1.0), "far enough before it")
	assert_false(BossGloom.hides(Vector2(3, 2.9), size, thing, 1.0), "behind it")
	assert_false(BossGloom.hides(Vector2(4.8, 4), size, thing, 1.0), "beside it")
	assert_false(BossGloom.hides(Vector2.ZERO, size, null, 1.0))
