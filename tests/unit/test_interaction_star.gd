extends GutTest
## The "you can use this" star: always there at rest without a glow, flashes at its own moments, and goes out with the
## thing it sits on. Timing is an in-memory fixture.

const SOURCE := "res://concept_art/interaction_star/interaction_star.txt"


func _star() -> InteractionStar:
	var settings := InteractionStarSettings.load_default().duplicate() as InteractionStarSettings
	settings.flash_seconds = 0.2
	settings.pause_min = 1.0
	settings.pause_max = 2.0
	var star := InteractionStar.new()
	star.settings = settings
	add_child_autofree(star)
	star.set_process(false)
	return star


func _shown(star: InteractionStar) -> int:
	return star.get_children(true).filter(func(node: Node) -> bool: return (node as Node3D).visible).size()


func test_it_rests_small_and_flashes_with_its_glow() -> void:
	var star: InteractionStar = _star()
	assert_true(star.visible)
	assert_eq(_shown(star), 1, "at rest only the small star, no glow")
	star.flash()
	assert_true(star.is_flashing())
	assert_eq(_shown(star), 2, "the full star and its glow")
	star._process(0.25)
	assert_false(star.is_flashing())
	star._process(0.9)
	assert_false(star.is_flashing(), "never sooner than the shortest rest")
	star._process(1.2)
	assert_true(star.is_flashing(), "never later than the longest rest")


func test_a_thing_that_cannot_be_used_has_no_star() -> void:
	var star: InteractionStar = _star()
	star.usable = false
	assert_false(star.visible)
	assert_false(star.is_processing())
	star.usable = true
	assert_true(star.visible)
	assert_true(star.is_processing())


func test_used_up_dungeon_things_lose_their_star() -> void:
	var well := SacrificialWell.new()
	add_child_autofree(well)
	assert_true(_star_of(well).usable)
	well.set_spent(true)
	assert_false(_star_of(well).usable)
	for kind: MapNodeData.Kind in [MapNodeData.Kind.CAMPFIRE, MapNodeData.Kind.CAULDRON, MapNodeData.Kind.ALTAR,
			MapNodeData.Kind.SHOP]:
		var piece := Centrepiece.new()
		piece.kind = kind
		add_child_autofree(piece)
		assert_true(_star_of(piece).usable)
		piece.set_spent(true)
		assert_false(_star_of(piece).usable)
	var spot := GatheringSpot.new()
	var gives := IngredientAmount.new()
	gives.ingredient = IngredientData.new()
	gives.amount = 2
	spot.yields = [gives]
	add_child_autofree(spot)
	spot.set_presses_left(1)
	assert_true(_star_of(spot).usable)
	spot.set_presses_left(0)
	assert_false(_star_of(spot).usable)
	var pentagram := Pentagram.new()
	add_child_autofree(pentagram)
	assert_false(_star_of(pentagram).usable, "the way home is still shut")
	pentagram.set_active(true)
	assert_true(_star_of(pentagram).usable)


func test_a_star_leaves_for_a_fight_with_its_thing_and_comes_back() -> void:
	var well := SacrificialWell.new()
	add_child_autofree(well)
	var star: InteractionStar = _star_of(well)
	var sheets: Array[Node] = star.get_children(true)
	var materials: Array = sheets.map(func(node: Node) -> Material: return (node as MeshInstance3D).material_override)
	var fader := FightFader.new(self)
	fader.fade_to(well, 0.0, 0.0)
	star.flash()
	for sheet: Node in sheets:
		assert_eq((sheet as MeshInstance3D).layers, 0, "nothing of it is drawn, a flash neither")
	fader.restore_all(0.0)
	for i: int in sheets.size():
		assert_ne((sheets[i] as MeshInstance3D).layers, 0)
		assert_eq((sheets[i] as MeshInstance3D).material_override, materials[i])


func test_the_drawings_are_the_owner_s_exact_pixels() -> void:
	var settings: InteractionStarSettings = InteractionStarSettings.load_default()
	var drawings: Dictionary[String, Texture2D] = {"rest": settings.rest, "full": settings.full, "glow": settings.glow}
	var image: Image = null
	var y: int = 0
	var checked: int = 0
	var inks: Dictionary[String, Color] = {}
	for line: String in FileAccess.get_file_as_string(SOURCE).split("\n"):
		if line.is_empty() or line.begins_with("#"):
			continue
		if line.contains(" "):
			image = drawings[line.get_slice(" ", 0)].get_image()
			assert_eq("%dx%d" % [image.get_width(), image.get_height()], line.get_slice(" ", 1).trim_suffix(","))
			y = 0
			continue
		for x: int in line.length():
			var pixel: Color = image.get_pixel(x, y)
			if line[x] == ".":
				assert_eq(pixel.a, 0.0)
			else:
				assert_eq(pixel, inks.get_or_add(line[x], pixel), "one colour per letter")
			checked += 1
		y += 1
	assert_eq(checked, 9 * 9 + 13 * 13 + 21 * 21)
	assert_eq(inks.values().size(), 5)


func test_a_shadow_can_lie_behind_the_foot() -> void:
	var thing := Node3D.new()
	add_child_autofree(thing)
	thing.position = Vector3(2, 0, 3)
	assert_almost_eq(GroundShadow.attach(thing, 1.0).global_position.z, 3.0, 0.001)
	assert_almost_eq(GroundShadow.attach(thing, 1.0, 0.25).global_position.z, 2.75, 0.001)


func _star_of(thing: Node) -> InteractionStar:
	if thing is InteractionStar:
		return thing as InteractionStar
	for child: Node in thing.get_children(true):
		var found: InteractionStar = _star_of(child)
		if found != null and not found.is_queued_for_deletion():
			return found
	return null
