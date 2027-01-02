extends GutTest
## The rules of the small pentagram where the witch arrives ([WayHome]).


func _node(level: int, is_final: bool = false) -> MapNodeData:
	var node := MapNodeData.new()
	node.level = level
	node.is_final = is_final
	return node


func test_rooms_between_the_first_and_the_final_one_have_it() -> void:
	var settings := DungeonSettings.new()
	settings.way_home_from_level = 2
	assert_false(WayHome.is_in(_node(1), settings), "not the first room, nor the prologue")
	assert_true(WayHome.is_in(_node(2), settings))
	assert_true(WayHome.is_in(_node(6), settings))
	assert_false(WayHome.is_in(_node(7, true), settings), "the boss room has its own")
	assert_false(WayHome.is_in(null, settings), "no map, no way home")


func test_a_press_counts_only_outside_fights_and_grace_and_when_it_is_fresh() -> void:
	var rules := RoomRules.new()
	rules.grace_seconds = 1.0
	rules.add_enemy(&"a", RoomRules.Role.OPTIONAL)
	rules.start_grace()
	var way_home := WayHome.new()
	way_home.tick(false)
	assert_false(way_home.is_ready(rules), "just arrived")
	rules.tick(1.1)
	assert_true(way_home.is_ready(rules))
	way_home.rest()
	way_home.tick(true)
	assert_false(way_home.is_ready(rules), "the press that closed a line or came through the gate")
	way_home.tick(false)
	way_home.tick(true)
	assert_true(way_home.is_ready(rules), "let go and pressed again")
	rules.begin_fight(&"a")
	assert_false(way_home.is_ready(rules), "never in a fight")
	rules.end_fight(true)
	assert_false(way_home.is_ready(rules), "nor right after one")


func test_it_needs_free_ground() -> void:
	var floors: Array[Rect2] = [Rect2(-5, -5, 5, 10), Rect2(0, -5, 5, 10)]
	var none: Array[Rect2] = []
	var far: Array[Vector2] = [Vector2(WayHome.THING_CLEAR, 0)]
	assert_eq(WayHome.problems(Vector2.ZERO, floors, none, far), [] as Array[String], "floors may meet under it")
	assert_eq(WayHome.problems(Vector2(4.5, 0), floors, none, []).size(), 1, "over the edge")
	assert_eq(WayHome.problems(Vector2.ZERO, floors, [Rect2(1, -1, 1, 2)], []).size(), 1, "a wall")
	assert_eq(WayHome.problems(Vector2.ZERO, floors, none, [Vector2(1, 1)]).size(), 1, "a gathering spot")
	assert_eq(WayHome.problems(Vector2.ZERO, floors, none, [], [Rect2(0.5, 0.5, 0, 0)]).size(), 1, "a drawing")


func test_its_star_shows_and_its_glow_and_star_leave_for_a_fight() -> void:
	var piece := (load("res://features/dungeon/world/way_home.tscn") as PackedScene).instantiate() as Pentagram
	add_child_autofree(piece)
	piece.set_active(true)
	var leaving: Array[Node] = piece.get_children(true).filter(func(part: Node) -> bool: return part.is_in_group(FightFader.DECOR_GROUP))
	assert_true(leaving.any(func(part: Node) -> bool: return part is GlowSprite and (part as GlowSprite).lit))
	assert_true(leaving.any(func(part: Node) -> bool: return part is InteractionStar and (part as InteractionStar).usable))
	assert_true(piece.active_art.usable, "the parasite never touches it")
	assert_almost_eq(piece.radius, WayHome.RADIUS, 0.001)
	assert_almost_eq(piece.active_art.size_metres().x, WayHome.RADIUS * 2.0, 0.05, "drawn at its own size")
