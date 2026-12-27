extends GutTest
## FightOcclusion: which props hide a fight actor. In-memory boxes only.

const C = FightOcclusion.Candidate
const A = FightOcclusion.ActorBox

var cam: Array[Vector3] = [Vector3(0.0, 3.0, 10.0)]
var actor: Array[FightOcclusion.ActorBox]


func before_each() -> void:
	actor = [A.make(Vector3.ZERO, 1.8, 0.4)]


func _box(center: Vector3, size: Vector3, xf: Transform3D = Transform3D.IDENTITY) -> FightOcclusion.Candidate:
	return C.make(AABB(center - size * 0.5, size), xf)


func _run(cands: Array[FightOcclusion.Candidate], inflate: float = 0.1, min_samples: int = 2, cams: Array[Vector3] = cam) -> Array[int]:
	return FightOcclusion.blockers(cams, actor, cands, inflate, min_samples)


func test_box_between_camera_and_actor_blocks() -> void:
	var cands: Array[FightOcclusion.Candidate] = [_box(Vector3(0, 1.5, 5), Vector3(3, 3, 1))]
	assert_eq(_run(cands), [0])


func test_box_behind_actor_does_not() -> void:
	var cands: Array[FightOcclusion.Candidate] = [_box(Vector3(0, 1.5, -5), Vector3(3, 3, 1))]
	assert_eq(_run(cands), [])


func test_box_beside_the_line_does_not() -> void:
	var cands: Array[FightOcclusion.Candidate] = [_box(Vector3(6, 1.5, 5), Vector3(1, 3, 1))]
	assert_eq(_run(cands), [])


func test_prop_adjacent_to_actor_does_not() -> void:
	# Right next to the actor and slightly toward the camera; its entry is within the actor's own width.
	var cands: Array[FightOcclusion.Candidate] = [_box(Vector3(0.95, 1.5, 0.0), Vector3(1.0, 3, 0.6))]
	assert_eq(_run(cands), [])


func test_flat_decal_does_not() -> void:
	var cands: Array[FightOcclusion.Candidate] = [_box(Vector3(0, 0.0, 4), Vector3(6, 0.05, 6))]
	assert_eq(_run(cands), [])


func test_candidate_containing_the_feet_is_ignored() -> void:
	var cands: Array[FightOcclusion.Candidate] = [_box(Vector3(0, 1.0, 0), Vector3(4, 2, 4))]
	assert_eq(_run(cands), [])


func test_a_prop_touching_the_feet_hides_only_when_it_says_so() -> void:
	# A tall pillar right against the actor, on the camera's side.
	var cands: Array[FightOcclusion.Candidate] = [_box(Vector3(0, 5, 0.55), Vector3(1.0, 10, 1.0))]
	assert_eq(_run(cands), [])
	cands[0].counts_when_touched = true
	assert_eq(_run(cands), [0])


func test_rotated_wall_uses_its_oriented_box() -> void:
	# A thin wall 6 m long, turned 45 degrees and placed beside the line: its world box reaches the line, the wall does not.
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(45.0)), Vector3(2.7, 0, 5))
	var wall := C.make(AABB(Vector3(-3, 0, -0.1), Vector3(6, 3, 0.2)), xf)
	assert_true(wall.world_aabb().grow(0.1).intersects(AABB(Vector3(0.0, 0, 0), Vector3(0.5, 2, 10))), "the world box would hit")
	var cands: Array[FightOcclusion.Candidate] = [wall]
	assert_eq(_run(cands), [], "the oriented box misses")
	var in_way := C.make(AABB(Vector3(-3, 0, -0.1), Vector3(6, 3, 0.2)), Transform3D(Basis(Vector3.UP, deg_to_rad(45.0)), Vector3(0, 0, 5)))
	var cands2: Array[FightOcclusion.Candidate] = [in_way]
	assert_eq(_run(cands2), [0])


func test_min_samples_decides_for_a_low_box() -> void:
	# Hides only the feet row (3 samples) from a high camera.
	var cands: Array[FightOcclusion.Candidate] = [_box(Vector3(0, 0.3, 4), Vector3(3, 0.6, 1))]
	assert_eq(_run(cands, 0.0, 1, [Vector3(0, 1.0, 10)]), [0])
	assert_eq(_run(cands, 0.0, 4, [Vector3(0, 1.0, 10)]), [])


func test_box_behind_the_camera_does_not() -> void:
	var cands: Array[FightOcclusion.Candidate] = [_box(Vector3(0, 1.5, 14), Vector3(3, 3, 1))]
	assert_eq(_run(cands), [])


func test_second_camera_can_be_the_one_that_is_blocked() -> void:
	var cands: Array[FightOcclusion.Candidate] = [_box(Vector3(8, 1.5, 0), Vector3(1, 3, 3))]
	var cams: Array[Vector3] = [Vector3(0, 3, 10), Vector3(16, 3, 0)]
	assert_eq(_run(cands, 0.1, 2, [cams[0]]), [])
	assert_eq(_run(cands, 0.1, 2, cams), [0])


func test_indices_ascend_without_duplicates() -> void:
	var cands: Array[FightOcclusion.Candidate] = [
		_box(Vector3(0, 1.5, 6), Vector3(3, 3, 1)),
		_box(Vector3(30, 1.5, 6), Vector3(3, 3, 1)),
		_box(Vector3(0, 1.5, 4), Vector3(3, 3, 1)),
	]
	var cams: Array[Vector3] = [Vector3(0, 3, 10), Vector3(0, 2, 12)]
	assert_eq(_run(cands, 0.1, 2, cams), [0, 2])


func test_inflate_turns_a_graze_into_a_hit() -> void:
	# The box edge stops just short of the line to the actor's left samples.
	var cands: Array[FightOcclusion.Candidate] = [_box(Vector3(-1.0, 1.5, 5), Vector3(1.0, 3, 1))]
	var before: Array[int] = _run(cands, 0.0, 1)
	var after: Array[int] = _run(cands, 0.6, 1)
	assert_eq(before, [])
	assert_eq(after, [0])


func test_empty_inputs_give_nothing() -> void:
	var none_c: Array[FightOcclusion.Candidate] = []
	assert_eq(_run(none_c), [])
	var cands: Array[FightOcclusion.Candidate] = [_box(Vector3(0, 1.5, 5), Vector3(3, 3, 1))]
	var no_cams: Array[Vector3] = []
	assert_eq(FightOcclusion.blockers(no_cams, actor, cands, 0.1, 2), [])
	var no_actors: Array[FightOcclusion.ActorBox] = []
	assert_eq(FightOcclusion.blockers(cam, no_actors, cands, 0.1, 2), [])


func test_broad_phase_matches_brute_force() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	for round_i: int in 6:
		var cands: Array[FightOcclusion.Candidate] = []
		for i: int in 40:
			var size := Vector3(rng.randf_range(0.2, 4.0), rng.randf_range(0.0, 4.0), rng.randf_range(0.2, 4.0))
			var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)), Vector3(rng.randf_range(-15, 15), 0, rng.randf_range(-15, 15)))
			cands.append(C.make(AABB(Vector3(-size.x * 0.5, 0, -size.z * 0.5), size), xf))
		var cams: Array[Vector3] = [Vector3(rng.randf_range(-3, 3), 3, rng.randf_range(8, 14)), Vector3(rng.randf_range(-3, 3), 2, rng.randf_range(4, 9))]
		var acts: Array[FightOcclusion.ActorBox] = [A.make(Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2)), 1.8, 0.4), A.make(Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 0)), 2.4, 0.7)]
		assert_eq(FightOcclusion.blockers(cams, acts, cands, 0.15, 2), FightOcclusion.blockers_brute(cams, acts, cands, 0.15, 2), "round %d" % round_i)
