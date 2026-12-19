extends GutTest
## The shipped room sections keep the authoring rules, and the library is usable by the generator: invariants only
## (no counts or names pinned), so adding or retuning sections never breaks them.

const LIBRARY := "res://data/dungeon/section_library.tres"
const RECIPES: Array[String] = ["res://data/dungeon/recipes/combat_room.tres", "res://data/dungeon/recipes/perk_room.tres"]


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
	for role: String in ["door", "feature", "chamber"]:
		for dir: int in 4:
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


func test_the_library_has_every_role_the_recipes_use() -> void:
	var roles: Dictionary[String, int] = {}
	for info: SectionInfo in _infos():
		for role: String in info.roles:
			roles[role] = roles.get(role, 0) + 1
	for role: String in ["entry", "corridor", "corner", "hub", "chamber", "door", "feature"]:
		assert_gt(roles.get(role, 0), 0, "a section with the role '%s'" % role)
	assert_gt(roles.get("entry", 0), 1, "more than one entry, or every room starts the same")


func test_the_recipes_build_rooms_that_pass_the_checks() -> void:
	for path: String in RECIPES:
		var recipe: RoomRecipe = load(path) as RoomRecipe
		assert_not_null(recipe, "%s loads" % path)
		assert_not_null(recipe.library, "%s has a library" % path)
		assert_not_null(recipe.ramp, "%s has an encounter ramp" % path)
		var perk: bool = path.contains("perk")
		var built: int = 0
		for s: int in 12:
			var plan: RoomPlan = RoomGenerator.generate(s * 101 + 7, 4, 2, perk, recipe)
			if plan != null and RoomPlanCheck.validate(plan, recipe).is_empty():
				built += 1
		assert_gt(built, 6, "%s: most seeds give a room that passes" % path)
