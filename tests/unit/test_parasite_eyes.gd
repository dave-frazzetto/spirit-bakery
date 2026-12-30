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
	assert_gt(eyed, 0)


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
