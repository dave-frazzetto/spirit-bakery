extends GutTest
## Which cosmetic prop stands in which slot (CosmeticPicker): a pure function of the room seed, and only props that fit
## the slot's placement, size and the room's biome. Built on in-memory props and sections, never on data/ values
## (only that every shipped prop names a biome and every biome has props).

const PROPS_PATH := "res://data/dungeon/props/prop_library.tres"


func _prop(id: String, size: int = CosmeticProp.Size.SMALL, placements: int = CosmeticProp.Placement.FLOOR,
		cap: int = 0, biomes: int = DungeonBiome.Kind.FOREST) -> CosmeticProp:
	var prop := CosmeticProp.new()
	prop.id = StringName(id)
	prop.size = size as CosmeticProp.Size
	prop.placements = placements
	prop.max_per_room = cap
	prop.biomes = biomes
	return prop


func _library(props: Array[CosmeticProp]) -> CosmeticPropLibrary:
	var library := CosmeticPropLibrary.new()
	library.props = props
	return library


func _slot(placement: int = CosmeticProp.Placement.FLOOR, size: int = CosmeticProp.Size.SMALL, chance: float = 1.0) -> SectionInfo.CosmeticSlotInfo:
	var slot := SectionInfo.CosmeticSlotInfo.new()
	slot.placement = placement
	slot.max_size = size
	slot.fill_chance = chance
	return slot


## A plan of [param sections] identical sections far apart, each with [param slots] as its cosmetic slots.
func _plan(slots: Array, sections: int = 1, biome: DungeonBiome.Kind = DungeonBiome.Kind.FOREST, seed_value: int = 7) -> RoomPlan:
	var plan := RoomPlan.new()
	plan.seed_value = seed_value
	plan.biome = biome
	for i: int in sections:
		var info: SectionInfo = SectionKit.make("s%d" % i, ["chamber"] as Array[String], Vector2(10, 10))
		for slot: SectionInfo.CosmeticSlotInfo in slots:
			info.cosmetics.append(slot)
		var placed := RoomPlan.Placed.new()
		placed.info = info
		placed.offset = Vector2(100.0 * i, 0)
		plan.placed.append(placed)
	return plan


func test_no_library_or_no_props_means_bare_rooms() -> void:
	var plan: RoomPlan = _plan([_slot()])
	assert_eq(CosmeticPicker.pick(plan, null).size(), 0, "no library")
	assert_eq(CosmeticPicker.pick(plan, _library([] as Array[CosmeticProp])).size(), 0, "an empty library")


func test_the_same_seed_gives_the_same_props() -> void:
	var library: CosmeticPropLibrary = _library([_prop("a"), _prop("b"), _prop("c")] as Array[CosmeticProp])
	var slots: Array = [_slot(1, 1, 0.7), _slot(1, 1, 0.7), _slot(1, 1, 0.7)]
	var first: Dictionary[Vector2i, CosmeticPicker.Pick] = CosmeticPicker.pick(_plan(slots, 4), library)
	var again: Dictionary[Vector2i, CosmeticPicker.Pick] = CosmeticPicker.pick(_plan(slots, 4), library)
	assert_eq(first.keys(), again.keys(), "the same slots are filled")
	for key: Vector2i in first:
		assert_eq(first[key].prop.id, again[key].prop.id, "with the same prop at %s" % key)
		assert_eq(first[key].jitter, again[key].jitter, "and the same jitter")
	var other: Dictionary[Vector2i, CosmeticPicker.Pick] = CosmeticPicker.pick(_plan(slots, 4, DungeonBiome.Kind.FOREST, 8), library)
	var differs: bool = other.keys() != first.keys()
	for key: Vector2i in first:
		if other.has(key) and (other[key].prop.id != first[key].prop.id or other[key].jitter != first[key].jitter):
			differs = true
	assert_true(differs, "another seed dresses the room differently")


func test_a_prop_must_fit_the_slot_and_the_biome() -> void:
	var small_floor: CosmeticProp = _prop("small_floor")
	var big: CosmeticProp = _prop("big", CosmeticProp.Size.LARGE)
	var wall_only: CosmeticProp = _prop("wall_only", CosmeticProp.Size.SMALL, CosmeticProp.Placement.WALL)
	var elsewhere: CosmeticProp = _prop("elsewhere", CosmeticProp.Size.SMALL, CosmeticProp.Placement.FLOOR, 0,
			DungeonBiome.Kind.CAVES | DungeonBiome.Kind.BOSS)
	var library: CosmeticPropLibrary = _library([big, wall_only, elsewhere] as Array[CosmeticProp])
	assert_eq(CosmeticPicker.pick(_plan([_slot()]), library).size(), 0, "too big, wrong place and wrong biome: nothing fits")
	library.props.append(small_floor)
	var picked: Dictionary[Vector2i, CosmeticPicker.Pick] = CosmeticPicker.pick(_plan([_slot()]), library)
	assert_eq(picked[Vector2i(0, 0)].prop.id, &"small_floor", "only the one that fits is used")
	var wall: Dictionary[Vector2i, CosmeticPicker.Pick] = CosmeticPicker.pick(
			_plan([_slot(CosmeticProp.Placement.WALL)]), library)
	assert_eq(wall[Vector2i(0, 0)].prop.id, &"wall_only", "a wall slot takes a wall prop")
	var large: Dictionary[Vector2i, CosmeticPicker.Pick] = CosmeticPicker.pick(
			_plan([_slot(CosmeticProp.Placement.FLOOR, CosmeticProp.Size.LARGE)]), _library([big] as Array[CosmeticProp]))
	assert_eq(large[Vector2i(0, 0)].prop.id, &"big", "a large slot takes a large prop")
	for biome: DungeonBiome.Kind in DungeonBiome.Kind.values():
		var there: bool = not CosmeticPicker.pick(_plan([_slot()], 1, biome), _library([elsewhere] as Array[CosmeticProp])).is_empty()
		assert_eq(there, biome in [DungeonBiome.Kind.CAVES, DungeonBiome.Kind.BOSS], "only in the biomes it names (%d)" % biome)


func test_two_of_a_kind_never_stand_side_by_side() -> void:
	var near: SectionInfo.CosmeticSlotInfo = _slot()
	var beside: SectionInfo.CosmeticSlotInfo = _slot()
	beside.pos = Vector2(3, 0)
	var far: SectionInfo.CosmeticSlotInfo = _slot()
	far.pos = Vector2(9, 0)
	var library: CosmeticPropLibrary = _library([_prop("a")] as Array[CosmeticProp])
	library.repeat_distance = 5.0
	assert_eq(CosmeticPicker.pick(_plan([near, beside, far]), library).keys(), [Vector2i(0, 0), Vector2i(0, 2)] as Array[Vector2i],
			"the slot beside it stays empty")
	library.props.append(_prop("b"))
	var picks: Dictionary[Vector2i, CosmeticPicker.Pick] = CosmeticPicker.pick(_plan([near, beside, far]), library)
	assert_eq(picks.size(), 3, "another kind fills it")
	assert_ne(picks[Vector2i(0, 0)].prop.id, picks[Vector2i(0, 1)].prop.id)


func test_a_prop_stays_within_its_cap_per_room() -> void:
	var only: CosmeticProp = _prop("only", CosmeticProp.Size.SMALL, CosmeticProp.Placement.FLOOR, 2)
	var picked: Dictionary[Vector2i, CosmeticPicker.Pick] = CosmeticPicker.pick(
			_plan([_slot(), _slot(), _slot()], 3), _library([only] as Array[CosmeticProp]))
	assert_eq(picked.size(), 2, "three places far apart, one prop, capped at two")


func test_slots_fill_by_their_chance() -> void:
	var library: CosmeticPropLibrary = _library([_prop("a")] as Array[CosmeticProp])
	assert_eq(CosmeticPicker.pick(_plan([_slot(1, 1, 0.0)], 5), library).size(), 0, "chance 0 stays empty")
	var full: Dictionary[Vector2i, CosmeticPicker.Pick] = CosmeticPicker.pick(_plan([_slot(1, 1, 1.0)], 5), _library([_prop("a")] as Array[CosmeticProp]))
	assert_eq(full.size(), 5, "chance 1 always fills")


func test_an_unfilled_slot_does_not_move_the_others() -> void:
	var library: CosmeticPropLibrary = _library([_prop("a"), _prop("b"), _prop("c")] as Array[CosmeticProp])
	var with_gap: Dictionary[Vector2i, CosmeticPicker.Pick] = CosmeticPicker.pick(_plan([_slot(1, 1, 1.0), _slot(1, 1, 1.0)]), library)
	var without: Dictionary[Vector2i, CosmeticPicker.Pick] = CosmeticPicker.pick(_plan([_slot(1, 1, 0.0), _slot(1, 1, 1.0)]), library)
	assert_eq(with_gap[Vector2i(0, 1)].jitter, without[Vector2i(0, 1)].jitter, "the second slot rolls the same either way")


func test_the_slot_nearest_an_exit_takes_a_lit_thing() -> void:
	var lamp: CosmeticProp = _prop("lamp")
	lamp.lights_exits = true
	lamp.weight = 0.1
	var near: SectionInfo.CosmeticSlotInfo = _slot(CosmeticProp.Placement.FLOOR, CosmeticProp.Size.SMALL, 0.0)
	near.pos = Vector2(0, -3)
	var far: SectionInfo.CosmeticSlotInfo = _slot(CosmeticProp.Placement.FLOOR, CosmeticProp.Size.SMALL, 0.0)
	far.pos = Vector2(0, 4)
	var plan: RoomPlan = _plan([far, near])
	var door := SectionInfo.Door.new()
	door.pos = Vector2(0, -5)
	plan.placed[0].info.doors.append(door)
	var library: CosmeticPropLibrary = _library([_prop("a"), lamp] as Array[CosmeticProp])
	assert_eq(CosmeticPicker.pick(plan, library).size(), 0, "no exit in use: the chances alone decide")
	plan.door_slots[Vector2i(0, 0)] = 0
	var picks: Dictionary[Vector2i, CosmeticPicker.Pick] = CosmeticPicker.pick(plan, library)
	assert_eq(picks.keys(), [Vector2i(0, 1)] as Array[Vector2i], "only the slot by the door is filled")
	assert_eq(picks[Vector2i(0, 1)].prop.id, &"lamp")
	plan.biome = DungeonBiome.Kind.SUNLIT
	assert_eq(CosmeticPicker.pick(plan, library).size(), 0, "a biome without lit things leaves the exit to the chances")


func test_every_shipped_prop_names_a_biome_and_every_biome_has_something_to_place() -> void:
	var library := load(PROPS_PATH) as CosmeticPropLibrary
	var ids: Dictionary[StringName, bool] = {}
	var placed: int = 0
	for prop: CosmeticProp in library.props:
		assert_false(ids.has(prop.id), "%s is unique" % prop.id)
		ids[prop.id] = true
		assert_ne(prop.biomes, 0, "%s names at least one biome" % prop.id)
		assert_false(prop.art != null and prop.art.usable, "%s is not a thing the witch can use" % prop.id)
		placed |= prop.biomes
	for biome: DungeonBiome.Kind in DungeonBiome.Kind.values():
		assert_ne(placed & biome, 0, "biome %d has a prop" % biome)
		for size: int in [CosmeticProp.Size.SMALL, CosmeticProp.Size.MEDIUM]:
			for placement: int in CosmeticProp.Placement.values():
				assert_true(library.props.any(func(prop: CosmeticProp) -> bool: return prop.fits(placement, size, biome)),
						"biome %d has something for a slot of size %d, placement %d" % [biome, size, placement])


func test_the_hand_placed_rooms_hold_only_props_of_the_forest() -> void:
	for path: String in ["res://data/dungeon/unique_rooms/abyss_edge_room.tscn", "res://data/dungeon/unique_rooms/prologue_room.tscn"]:
		var room: Node = autofree((load(path) as PackedScene).instantiate())
		for node: Node in room.find_children("*", "StaticBody3D", true, false):
			var foot := node as SolidFoot
			if foot != null and foot.prop != null:
				assert_ne(foot.prop.biomes & DungeonBiome.Kind.FOREST, 0, "%s: %s" % [path.get_file(), foot.prop.id])
