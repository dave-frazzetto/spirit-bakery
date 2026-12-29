extends GutTest
## The walk-in find of a room (FindPicker): a pure function of the seed that changes nothing else of the plan, is left
## out where it does not fit and never costs a room its seed. In-memory sections and finds only.


func _find(id: String, footprint: Vector2 = Vector2(0.5, 0.4), at: Vector2 = Vector2(1.2, 0), level: int = 1) -> FindData:
	var find := FindData.new()
	find.id = StringName(id)
	find.min_level = level
	var rects: Array[Rect2] = [Rect2(at - footprint * 0.5, footprint)]
	find.set_footprint(rects, rects.duplicate())
	return find


func _library(finds: Array[FindData]) -> FindLibrary:
	var library := FindLibrary.new()
	library.finds = finds
	library.chance = 1.0
	library.clear_spawn = 1.0
	library.clear_door = 0.5
	library.clear_enemy = 0.2
	library.clear_enemy_box = 0.5
	library.clear_feature = 0.5
	return library


## The first seeds' plans that pass the check and have a spot a find could stand round.
func _plans(recipe: RoomRecipe, wanted: int = 5) -> Array[RoomPlan]:
	var out: Array[RoomPlan] = []
	for s: int in 200:
		var plan: RoomPlan = RoomGenerator.generate(s, 3, 2, false, recipe, SectionKit.KIND)
		if plan != null and RoomPlanCheck.validate(plan, recipe).is_empty() and not FindPicker.candidate_spots(plan).is_empty():
			out.append(plan)
			if out.size() == wanted:
				break
	return out


func test_the_same_seed_gives_the_same_find_and_leaves_the_plan_alone() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var library: FindLibrary = _library([_find("a"), _find("b")] as Array[FindData])
	for plan: RoomPlan in _plans(recipe):
		var seed_before: int = plan.seed_value
		var spots_before: Array = plan.kept_spots.keys()
		var well_before: Vector2i = plan.well
		var first: FindPicker.Pick = FindPicker.pick(plan, library, recipe)
		var again: FindPicker.Pick = FindPicker.pick(plan, library, recipe)
		assert_not_null(first, "a small find fits")
		if first == null:
			continue
		assert_eq([again.find.id, again.spot, again.at], [first.find.id, first.spot, first.at], "the same again")
		assert_eq([plan.seed_value, plan.kept_spots.keys(), plan.well], [seed_before, spots_before, well_before],
				"seed, spots and well untouched")
		assert_null(plan.find, "picking does not set it")


func test_it_stands_round_a_kept_spot_that_stays_reachable() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	for plan: RoomPlan in _plans(recipe):
		plan.find = FindPicker.pick(plan, _library([_find("a")] as Array[FindData]), recipe)
		if plan.find == null:
			fail_test("a small find fits")
			continue
		assert_true(plan.kept_spots.has(plan.find.spot), "a kept spot")
		assert_ne(plan.find.spot, plan.well, "not the well's")
		assert_gt(plan.find.spot.x, 0, "not the entry's")
		assert_eq(RoomPlanCheck.validate(plan, recipe), [] as Array[String], "playable with its boxes, the spot reached")


func test_a_find_that_does_not_fit_is_dropped() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var huge: FindData = _find("huge", Vector2(60, 60), Vector2.ZERO)
	for plan: RoomPlan in _plans(recipe, 2):
		assert_null(FindPicker.pick(plan, _library([huge] as Array[FindData]), recipe), "nowhere to put it")
		assert_eq(RoomPlanCheck.validate(plan, recipe), [] as Array[String], "the room itself still passes")


func test_no_find_stands_behind_a_column() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var library: FindLibrary = _library([_find("a")] as Array[FindData])
	var plan: RoomPlan = _plans(recipe, 1)[0]
	var made: FindPicker.Pick = FindPicker.pick(plan, library, recipe)
	var placed: RoomPlan.Placed = plan.placed[made.spot.x]
	var cover: Rect2 = made.covers()[0]
	placed.info.walls.append(Rect2(Vector2(cover.position.x, cover.end.y + 0.5) - placed.offset, Vector2(1.5, 1.5)))
	var again: FindPicker.Pick = FindPicker.place(plan, made.find, [made.spot] as Array[Vector2i], library, recipe)
	placed.info.walls.pop_back()
	assert_true(again == null or again.at != made.at, "not where a column would hide it")


func test_a_find_keeps_to_its_depths_and_out_of_the_final_room() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	for plan: RoomPlan in _plans(recipe, 1):
		assert_null(FindPicker.pick(plan, _library([_find("deep", Vector2(0.5, 0.4), Vector2(1.2, 0), 5)] as Array[FindData]),
				recipe), "too deep for this room")
		plan.final = true
		assert_null(FindPicker.pick(plan, _library([_find("a")] as Array[FindData]), recipe), "the boss's room has none")


func test_the_witch_is_pushed_out_of_a_box() -> void:
	var find: WalkInFind = autofree(WalkInFind.new())
	var body := StaticBody3D.new()
	body.name = "Solid"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1, 1, 0.4)
	shape.shape = box
	body.add_child(shape)
	find.add_child(body)
	var out: Vector3 = find.push_out(Vector3(0.1, 0, 0.1), 0.35)
	assert_almost_eq(out.z, 0.55, 0.001, "out by the nearest side")
	assert_eq(find.push_out(Vector3(3, 0, 0), 0.35), Vector3(3, 0, 0), "one standing clear stays")


func test_no_prop_stands_under_the_find() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var prop := CosmeticProp.new()
	prop.id = &"p"
	var props := CosmeticPropLibrary.new()
	props.props = [prop] as Array[CosmeticProp]
	var plan: RoomPlan = _plans(recipe, 1)[0]
	var placed: RoomPlan.Placed = plan.placed[1]
	var slot := SectionInfo.CosmeticSlotInfo.new()
	slot.fill_chance = 1.0
	placed.info.cosmetics.append(slot)
	var free: Dictionary[Vector2i, CosmeticPicker.Pick] = CosmeticPicker.pick(plan, props)
	var find: FindData = _find("a", Vector2(1, 1), Vector2.ZERO)
	plan.find = FindPicker.Pick.new()
	plan.find.find = find
	plan.find.at = placed.offset
	var covered: Dictionary[Vector2i, CosmeticPicker.Pick] = CosmeticPicker.pick(plan, props)
	placed.info.cosmetics.clear()
	assert_true(free.keys().any(func(k: Vector2i) -> bool: return plan.placed[k.x].offset == placed.offset), "filled without a find")
	assert_false(covered.keys().any(func(k: Vector2i) -> bool: return plan.placed[k.x].offset == placed.offset), "not under one")


func test_the_shipped_finds_load() -> void:
	var library: FindLibrary = FindLibrary.load_default()
	assert_not_null(library, "the library loads")
	var ids: Dictionary[StringName, bool] = {}
	for find: FindData in library.finds:
		assert_false(ids.has(find.id), "%s is unique" % find.id)
		ids[find.id] = true
		assert_false(find.covers().is_empty(), "%s has drawings" % find.id)
		assert_false(find.boxes().is_empty(), "%s has boxes at its feet" % find.id)
		var node := find.scene.instantiate() as WalkInFind
		for piece: FindPiece in node.get_pieces():
			assert_true(piece.art != null and not piece.art.is_placeholder(), "%s: %s is drawn" % [find.id, piece.name])
		node.free()
