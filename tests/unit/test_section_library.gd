extends GutTest
## The shipped room sections keep the authoring rules, and the library is usable by the generator: invariants only
## (no counts or names pinned), so adding or retuning sections never breaks them.

const LIBRARY := "res://data/dungeon/section_library.tres"
const RECIPES: Array[String] = ["res://data/dungeon/recipes/miniboss_room.tres", "res://data/dungeon/recipes/perk_room.tres"]


func _infos() -> Array[SectionInfo]:
	var library: SectionLibrary = load(LIBRARY) as SectionLibrary
	assert_not_null(library, "the library loads")
	return library.get_infos() if library != null else ([] as Array[SectionInfo])


func test_every_section_follows_the_authoring_rules() -> void:
	var library: SectionLibrary = load(LIBRARY) as SectionLibrary
	assert_eq(_infos().size(), library.sections.size(), "every listed scene is a RoomSection")
	for info: SectionInfo in _infos():
		var problems: PackedStringArray = SectionLint.check(info)
		assert_eq(problems.size(), 0, "%s: %s" % [info.id, "; ".join(problems)])


func test_section_names_are_unique() -> void:
	var seen: Dictionary[StringName, bool] = {}
	for info: SectionInfo in _infos():
		assert_false(seen.has(info.id), "%s appears once" % info.id)
		seen[info.id] = true


func test_every_socket_has_a_partner_that_can_join_it() -> void:
	# A leg can only continue where some section has the opposite socket of the same width, per role it needs.
	var infos: Array[SectionInfo] = _infos()
	# The boss section is entered from one side only: its leg is built first and turns until it fits.
	for role: String in ["door", "feature", "chamber"]:
		for dir: int in 4:
			if role == "door" and dir == SectionInfo.Dir.NORTH:
				continue  # the door itself stands on the north wall
			var found: bool = false
			for info: SectionInfo in infos:
				if info.has_role(role) and info.sockets.size() == 1 and info.sockets[0].dir == dir and info.sockets[0].width == 6:
					found = true
			assert_true(found, "a %s section with its 6 m socket facing %d" % [role, dir])
	for info: SectionInfo in infos:
		if info.has_role("entry"):
			continue
		for socket: SectionInfo.Socket in info.sockets:
			var partner: bool = false
			for other: SectionInfo in infos:
				for s: SectionInfo.Socket in other.sockets:
					if other != info and s.dir == SectionInfo.opposite(socket.dir) and s.width == socket.width:
						partner = true
			assert_true(partner, "%s: a socket facing %d has a partner" % [info.id, socket.dir])


func test_a_shop_chamber_can_join_every_way_in() -> void:
	for shop: bool in [true, false]:
		for dir: int in 4:
			assert_true(_infos().any(func(info: SectionInfo) -> bool:
				return info.has_role("feature") and info.is_shop() == shop and info.sockets[0].dir == dir and info.sockets[0].width == 6),
				"a feature chamber (shop: %s) with its 6 m socket facing %d" % [shop, dir])


## Every shop, the final room's too, stands between four giant columns; no other perk does.
func test_every_shop_room_has_its_keeper_between_four_giant_columns() -> void:
	var recipe: RoomRecipe = load("res://data/dungeon/recipes/perk_room.tres") as RoomRecipe
	# [kind, map level, doors, final room]
	for room: Array in [[MapNodeData.Kind.SHOP, 3, 2, false], [MapNodeData.Kind.SHOP, 6, 1, false],
			[MapNodeData.Kind.SHOP, 7, 0, true], [MapNodeData.Kind.ALTAR, 5, 2, false]]:
		var is_shop: bool = room[0] == MapNodeData.Kind.SHOP
		var built: int = 0
		var wrong: int = 0
		for s: int in 40:
			var plan: RoomPlan = RoomGenerator.generate(s * 37 + 11, room[1], room[2], true, recipe, room[0], room[3])
			if plan == null or not RoomPlanCheck.validate(plan, recipe).is_empty():
				continue
			built += 1
			var chamber: RoomPlan.Placed = plan.placed[plan.feature_index]
			var others: bool = plan.placed.any(func(p: RoomPlan.Placed) -> bool: return p != chamber and p.info.is_shop())
			if others or chamber.info.is_shop() != is_shop or is_shop and _columns_round(plan, chamber) != 4:
				wrong += 1
		assert_gt(built, 20, "%s: most seeds give a room" % [room])
		assert_eq(wrong, 0, "%s: rooms with the wrong chamber or columns" % [room])


## In how many of the four diagonal directions a giant column stands near the feature of [param chamber].
func _columns_round(plan: RoomPlan, chamber: RoomPlan.Placed) -> int:
	var at: Vector2 = chamber.world(chamber.info.feature)
	var corners: Dictionary[Vector2i, bool] = {}
	for wall: Rect2 in plan.world_walls():
		if minf(wall.size.x, wall.size.y) >= SectionLint.COLUMN_SIDE and InnerWallPlan.stays_tall(wall, [at] as Array[Vector2]):
			corners[Vector2i((wall.get_center() - at).sign())] = true
	return corners.size()


func test_every_door_section_faces_the_camera_and_is_never_entered_from_the_north() -> void:
	for info: SectionInfo in _infos():
		for door: SectionInfo.Door in info.doors:
			assert_true(door.faces_camera(), "%s: its door faces the camera" % info.id)
		if info.has_role("door"):
			assert_ne(info.sockets[0].dir, int(SectionInfo.Dir.NORTH), "%s: the door stands on the north wall, not the way in" % info.id)


func test_the_library_has_every_role_the_recipes_use() -> void:
	var roles: Dictionary[String, int] = {}
	for info: SectionInfo in _infos():
		for role: String in info.roles:
			roles[role] = roles.get(role, 0) + 1
	for role: String in ["entry", "corridor", "corner", "hub", "chamber", "door", "feature", "boss", "miniboss"]:
		assert_gt(roles.get(role, 0), 0, "a section with the role '%s'" % role)
	assert_gt(roles.get("entry", 0), 1, "more than one entry, or every room starts the same")


func test_the_recipes_build_rooms_that_pass_the_checks() -> void:
	for path: String in RECIPES:
		var recipe: RoomRecipe = load(path) as RoomRecipe
		assert_not_null(recipe, "%s loads" % path)
		assert_not_null(recipe.library, "%s has a library" % path)
		assert_not_null(recipe.ramp, "%s has an encounter ramp" % path)
		var perk: bool = path.contains("perk")
		var kind: int = MapNodeData.Kind.CAULDRON if perk else MapNodeData.Kind.MINIBOSS
		var built: int = 0
		for s: int in 12:
			var plan: RoomPlan = RoomGenerator.generate(s * 101 + 7, 4, 2, perk, recipe, kind)
			if plan != null and RoomPlanCheck.validate(plan, recipe).is_empty():
				built += 1
		assert_gt(built, 6, "%s: most seeds give a room that passes" % path)


func test_the_boss_section_is_the_only_one_with_a_boss_and_a_pentagram() -> void:
	var halls: int = 0
	for info: SectionInfo in _infos():
		if info.has_role("boss"):
			halls += 1
			assert_eq(info.roles.size(), 1, "%s: the boss role stands alone, so no other room can pick it" % info.id)
			assert_eq(info.bosses, 1, "%s holds the boss" % info.id)
			assert_eq(info.pentagrams, 1, "%s holds the pentagram" % info.id)
			assert_not_null(info.boss_encounter, "%s names its boss fight" % info.id)
		else:
			assert_eq(info.bosses + info.pentagrams, 0, "%s holds no boss and no pentagram" % info.id)
	assert_gt(halls, 0, "the library has a boss section")


func test_the_recipes_build_a_final_room_around_the_boss_section() -> void:
	for path: String in RECIPES:
		var recipe: RoomRecipe = load(path) as RoomRecipe
		var built: int = 0
		for s: int in 12:
			var plan: RoomPlan = RoomGenerator.generate(s * 53 + 5, 7, 0, false, recipe, SectionKit.KIND, true)
			if plan != null and RoomPlanCheck.validate(plan, recipe).is_empty():
				built += 1
				assert_gte(plan.boss_index, 0, "%s: the final room has its boss section" % path)
		assert_gt(built, 6, "%s: most seeds give a final room that passes" % path)


## Rule: nothing solid placed by hand stands where the boss fight stands, from whichever side she summons him,
## and he fights where he rose: on the pentagram.
func test_the_boss_fight_has_its_places_free_of_solid_decorations() -> void:
	var settings: FightLayoutSettings = load("res://data/dungeon/fight_layout.tres") as FightLayoutSettings
	for info: SectionInfo in _infos():
		if not info.has_role("boss"):
			continue
		for turn: int in 8:
			var request := FightPlanRequest.new()
			request.settings = settings
			request.enemy_count = info.boss_encounter.enemies.size()
			request.size_scale = WorldEnemy.BOSS_SCALE
			request.witch_xz = info.boss + Vector2.from_angle(TAU * turn / 8.0) * (info.boss_body.length() * 0.5 + 0.5)
			request.enemy_stays_at = info.boss
			request.walkable = info.floors
			request.obstacles = info.walls
			request.solids = info.walls
			var plan: FightPlan = FightFormation.plan(request)
			assert_ne(plan.variant, FightFormation.Variant.NONE, "%s: the fight has room" % info.id)
			assert_almost_eq((plan.centre + plan.offsets[FightFormation.FIRST_ENEMY_INDEX]).distance_to(info.boss), 0.0, 0.01)
			assert_almost_eq(info.boss.distance_to(info.pentagram), 0.0, 0.01, "%s: he rises out of the pentagram" % info.id)
			for spot: Vector2 in plan.offsets + plan.places:
				for solid: SectionInfo.Solid in info.solids:
					assert_gt(FindPicker.distance_to([solid.box] as Array[Rect2], plan.centre + spot), settings.half_depth,
							"%s: %s stands in the fight" % [info.id, solid.path])
