extends GutTest
## The movement rules of an enemy group (EnemyPatrol): idle, wander near home, chase when the witch is close and seen,
## give up and walk home. In-memory settings and a fake floor; no scene.

const STEP := 1.0 / 60.0


func _settings() -> PatrolSettings:
	var s := PatrolSettings.new()
	s.roam_radius = 2.5
	s.walk_speed = 1.1
	s.idle_min_seconds = 0.5
	s.idle_max_seconds = 1.0
	s.roam_aggro_radius = 6.0
	s.post_aggro_radius = 3.5
	s.chase_speed = 3.2
	s.return_speed = 2.0
	s.release_factor = 1.6
	s.leash = 9.0
	s.lose_sight_seconds = 2.0
	return s


func _open(_p: Vector2) -> bool:
	return true


func _patrol(roams: bool = true, seed_value: int = 1) -> EnemyPatrol:
	var s: PatrolSettings = _settings()
	return EnemyPatrol.new(s, Vector2(10, 10), roams, s.roam_aggro_radius if roams else s.post_aggro_radius, seed_value)


func _run(patrol: EnemyPatrol, seconds: float, witch: Vector2 = Vector2(100, 100), sees: bool = false,
		can_chase: bool = true, free: Callable = Callable()) -> void:
	var is_free: Callable = free if free.is_valid() else _open
	for i: int in int(seconds / STEP):
		patrol.step(STEP, witch, sees, can_chase, is_free)


func test_a_roaming_enemy_wanders_but_stays_near_home() -> void:
	var patrol: EnemyPatrol = _patrol()
	var farthest: float = 0.0
	var walked: bool = false
	for i: int in int(40.0 / STEP):
		patrol.step(STEP, Vector2(100, 100), false, true, _open)
		farthest = maxf(farthest, patrol.pos.distance_to(patrol.home))
		walked = walked or patrol.moved > 0.0
	assert_true(walked, "it walks now and then")
	assert_gt(farthest, 0.5, "and strays from home")
	assert_lte(farthest, 2.5 + 0.05, "but never beyond the roam radius")


func test_a_post_enemy_stands_still_until_the_witch_comes() -> void:
	var patrol: EnemyPatrol = _patrol(false)
	_run(patrol, 20.0)
	assert_eq(patrol.pos, patrol.home, "a guard does not wander")


func test_it_chases_a_witch_it_sees_and_closes_in() -> void:
	var patrol: EnemyPatrol = _patrol()
	var witch := Vector2(14, 10)
	_run(patrol, 0.2, witch, true)
	assert_true(patrol.is_chasing(), "she is within the aggro radius and seen")
	_run(patrol, 3.0, witch, true)
	assert_lt(patrol.pos.distance_to(witch), EnemyPatrol.STOP_SHORT + 0.1, "it walks up to her")


func test_it_ignores_a_witch_it_cannot_see_or_that_is_too_far() -> void:
	var patrol: EnemyPatrol = _patrol()
	_run(patrol, 0.5, Vector2(14, 10), false)
	assert_false(patrol.is_chasing(), "behind a wall: no chase")
	_run(patrol, 0.5, Vector2(30, 10), true)
	assert_false(patrol.is_chasing(), "far away: no chase")


func test_no_chase_while_chasing_is_not_allowed() -> void:
	var patrol: EnemyPatrol = _patrol()
	_run(patrol, 0.5, Vector2(12, 10), true, false)
	assert_false(patrol.is_chasing(), "grace period: it does not go for her")


func test_a_guard_notices_her_later_than_a_roamer() -> void:
	var guard: EnemyPatrol = _patrol(false)
	_run(guard, 0.2, Vector2(15.5, 10), true)
	assert_false(guard.is_chasing(), "5.5 m is outside a guard's reach")
	var roamer: EnemyPatrol = _patrol(true)
	_run(roamer, 0.2, Vector2(15.5, 10), true)
	assert_true(roamer.is_chasing(), "but inside a roamer's")


func test_it_gives_up_and_walks_home() -> void:
	var patrol: EnemyPatrol = _patrol()
	_run(patrol, 1.0, Vector2(14, 10), true)
	assert_true(patrol.is_chasing())
	# She runs away: far beyond the release distance.
	_run(patrol, 0.1, Vector2(60, 10), true)
	assert_ne(patrol.mode, EnemyPatrol.Mode.CHASE, "she is too far: it lets go")
	_run(patrol, 12.0, Vector2(60, 10), false)
	assert_lt(patrol.pos.distance_to(patrol.home), 2.6, "and ends up round its home again")


func test_it_gives_up_after_losing_sight_for_a_while() -> void:
	var patrol: EnemyPatrol = _patrol()
	_run(patrol, 0.5, Vector2(14, 10), true)
	assert_true(patrol.is_chasing())
	_run(patrol, 2.5, Vector2(14, 10), false)
	assert_false(patrol.is_chasing(), "no sight for longer than the limit")


func test_it_never_walks_where_the_floor_says_no() -> void:
	var patrol: EnemyPatrol = _patrol()
	var wall_at: float = 11.0
	var free: Callable = func(p: Vector2) -> bool: return p.x < wall_at
	_run(patrol, 5.0, Vector2(14, 10), true, true, free)
	assert_lt(patrol.pos.x, wall_at, "a wall stops the chase")
	var blocked_in: EnemyPatrol = _patrol()
	_run(blocked_in, 10.0, Vector2(100, 100), false, true, func(_p: Vector2) -> bool: return false)
	assert_eq(blocked_in.pos, blocked_in.home, "boxed in: it stays put")


func test_the_same_seed_walks_the_same_way() -> void:
	var a: EnemyPatrol = _patrol(true, 5)
	var b: EnemyPatrol = _patrol(true, 5)
	var c: EnemyPatrol = _patrol(true, 6)
	_run(a, 15.0)
	_run(b, 15.0)
	_run(c, 15.0)
	assert_eq(a.pos, b.pos, "deterministic")
	assert_ne(a.pos, c.pos, "another enemy wanders elsewhere")


func test_a_post_enemy_that_was_stuck_still_walks_home() -> void:
	var patrol: EnemyPatrol = _patrol(false)
	var wall_at: float = 11.0
	var free: Callable = func(p: Vector2) -> bool: return p.x < wall_at
	# Chase into a wall, lose her, then the wall is gone: it must still go back to its post.
	_run(patrol, 3.0, Vector2(14, 10), true, true, free)
	_run(patrol, 1.0, Vector2(60, 10), false, true, free)
	_run(patrol, 12.0, Vector2(60, 10), false, true, _open)
	assert_lt(patrol.pos.distance_to(patrol.home), 0.3, "a guard ends up at its door again")


func test_a_post_enemy_gets_home_past_a_box_in_its_way() -> void:
	var patrol: EnemyPatrol = _patrol(false)
	var box := Rect2(11, 9, 1, 2)
	var free: Callable = func(p: Vector2) -> bool: return not box.has_point(p)
	# Lured round the box, so that the straight way home meets it square on.
	_run(patrol, 1.0, Vector2(10, 13), true, true, free)
	_run(patrol, 1.5, Vector2(14, 13), true, true, free)
	_run(patrol, 1.5, Vector2(14, 10), true, true, free)
	assert_gt(patrol.pos.x, box.end.x, "it is on the far side of the box")
	_run(patrol, 12.0, Vector2(60, 10), false, true, free)
	assert_lt(patrol.pos.distance_to(patrol.home), 0.3, "a guard ends up at its door again")
	assert_eq(patrol.mode, EnemyPatrol.Mode.IDLE, "and can notice her again")


func test_it_does_not_start_a_chase_at_the_edge_of_its_leash() -> void:
	var patrol: EnemyPatrol = _patrol()
	patrol.pos = patrol.home + Vector2(8.5, 0)
	_run(patrol, 0.2, patrol.pos + Vector2(3, 0), true)
	assert_false(patrol.is_chasing(), "too far from home to take up a chase")


func test_it_stops_short_of_the_witch() -> void:
	var patrol: EnemyPatrol = _patrol()
	var witch := Vector2(14, 10)
	_run(patrol, 6.0, witch, true)
	assert_gt(patrol.pos.distance_to(witch), 0.5, "it does not walk into her")
