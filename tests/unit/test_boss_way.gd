extends GutTest
## The way to the boss: the round floor made of grid rows (RoundFloor and its prefab), how far along the corridor the
## witch is (BossApproach), the ground a section keeps to itself, and the camera's move back.

const ARENA: PackedScene = preload("res://features/dungeon/world/round_arena.tscn")


func _floor() -> RoundFloor:
	return RoundFloor.make(Vector2(3, -5), 14.0, 3.0)


func test_the_rows_cover_the_drawn_circle_and_lie_on_the_grid() -> void:
	var shape: RoundFloor = _floor()
	var rows: Array[Rect2] = shape.strips()
	for degrees: int in range(0, 360, 3):
		var at: Vector2 = shape.at(deg_to_rad(degrees), 0.02)
		assert_true(rows.any(func(row: Rect2) -> bool: return row.has_point(at)), "%d degrees lies on a row" % degrees)
	for i: int in rows.size():
		assert_eq(rows[i], Rect2(rows[i].position.round(), rows[i].size.round()), "whole metres")
		for j: int in i:
			assert_false(rows[i].intersects(rows[j]), "no row on another")


func test_its_walls_stand_on_the_rows_and_leave_the_way_in_open() -> void:
	var shape: RoundFloor = _floor()
	for block: Rect2 in shape.wall_blocks():
		assert_true(shape.strips().any(func(row: Rect2) -> bool: return row.grow(0.001).encloses(block)), "%s on a row" % block)
		assert_false(block.has_point(shape.centre))
		assert_false(block.intersects(Rect2(shape.centre + Vector2(-2.4, 0), Vector2(4.8, 14))), "the way in is free of %s" % block)


func test_distances_follow_the_circle() -> void:
	var shape: RoundFloor = _floor()
	assert_eq(shape.off_floor(shape.centre), 0.0)
	assert_almost_eq(shape.off_floor(shape.at(PI, -2.0)), 2.0, 0.01, "two metres past the far edge")
	assert_almost_eq(shape.to_fog(shape.at(PI * 0.5, 1.5)), 1.5, 0.01, "the fogged side")
	assert_gt(shape.to_fog(shape.at(deg_to_rad(30.0))), 1.0, "the edge towards the camera is open")


func test_the_prefab_is_what_the_plan_says() -> void:
	var arena: RoundArena = add_child_autofree(ARENA.instantiate())
	var shape: RoundFloor = arena.get_shape()
	var rows: Array[Rect2] = shape.strips()
	assert_eq(arena.get_patches().size(), rows.size(), "run tools/rooms/build_round_arena.gd again")
	for patch: GroundPatch in arena.get_patches():
		assert_has(rows, Rect2(Vector2(patch.position.x, patch.position.z) - patch.size * 0.5, patch.size))
	assert_eq(arena.get_blocks().size(), shape.wall_blocks().size())


func test_the_boss_sections_places_agree_with_its_floors() -> void:
	for info: SectionInfo in (load("res://data/dungeon/section_library.tres") as SectionLibrary).get_infos():
		if not info.has_role("boss"):
			continue
		var root: Node3D = add_child_autofree(info.scene.instantiate())
		var places: Array[Node] = root.find_children("*", "Node3D", true, false).filter(
				func(node: Node) -> bool: return node is BossPlaces)
		assert_eq(places.size(), 1, "%s marks its places" % info.id)
		var approach: BossApproach = (places[0] as BossPlaces).get_approach()
		for at: Vector2 in [approach.arena_centre, approach.start.lerp(approach.end, 0.5), approach.end]:
			assert_true(info.floors.any(func(rect: Rect2) -> bool: return rect.grow(0.01).has_point(at)), "%s is floor" % at)
		assert_almost_eq(approach.start, info.sockets[0].pos, Vector2.ONE * 0.01, "the corridor starts at the socket")


func test_how_far_along_the_corridor_she_is() -> void:
	var approach := BossApproach.new()
	approach.start = Vector2(2, 70)
	approach.end = Vector2(2, 10)
	approach.arena_centre = Vector2(2, -4)
	approach.arena_radius = 14.0
	assert_eq(approach.progress(Vector2(2, 80)), 0.0)
	assert_almost_eq(approach.progress(Vector2(4, 40)), 0.5, 0.001, "to the side counts the same")
	assert_eq(approach.progress(approach.arena_centre), 1.0)
	assert_true(approach.contains(Vector2(3, 30)) and approach.contains(Vector2(-10, -4)))
	assert_false(approach.contains(Vector2(8, 30)) or approach.contains(Vector2(2, 75)), "a room beside or before it")
	assert_eq(approach.progress(Vector2(8, 30)), 0.0, "a room beside it is not on the way")


func test_a_section_keeps_its_margin_but_not_past_its_socket() -> void:
	var root := RoomSection.new()
	root.data = SectionData.new()
	root.data.margin = 3.0
	var patch := GroundPatch.new()
	patch.size = Vector2(6, 20)
	root.add_child(patch)
	var socket := SectionSocket.new()
	socket.facing = SectionSocket.Facing.SOUTH
	socket.position = Vector3(0, 0, 10)
	root.add_child(socket)
	var scene := PackedScene.new()
	patch.owner = root
	socket.owner = root
	scene.pack(root)
	root.free()
	var info: SectionInfo = SectionInfo.from_scene(scene)
	assert_eq(info.claims, [Rect2(-6, -13, 12, 23)] as Array[Rect2])


func test_the_camera_moves_back_evenly_towards_the_middle() -> void:
	assert_eq(CameraPullBack.amount(20.0, 16.0, 8.0), 0.0)
	assert_eq(CameraPullBack.amount(3.0, 16.0, 8.0), 1.0)
	var last: float = 0.0
	for step: int in 81:
		var share: float = CameraPullBack.amount(16.0 - step * 0.1, 16.0, 8.0)
		assert_between(share - last, 0.0, 0.03, "no jump")
		last = share
