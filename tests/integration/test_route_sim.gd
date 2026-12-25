extends GutTest
## Smoke test of the full-run route simulator (tests/support/route_sim.gd): it plays whole runs on the real map
## without errors. No balance numbers are checked.


func test_two_runs_play_through_the_real_map() -> void:
	var r: Dictionary = RouteSim.run_batch(2, "rarest")
	assert_eq(int(r["runs"]), 2)
	var shares: Array = r["shares"]
	assert_eq(shares.size(), 2)
	for s: Variant in shares:
		assert_between(float(s), 0.0, 1.0)
	var summary: Dictionary = RouteSim.summary(r)
	assert_between(float(summary["median_share"]), 0.0, 1.0)
	assert_ne(RouteSim.format("smoke", r), "")
	# The rarity sums count every run and each offer once per level (offers and slots, no balance numbers).
	var rarity: Dictionary = r["rarity"]
	assert_eq(int(rarity["runs"]), 2)
	var offers: int = 0
	for key: String in rarity:
		if key.begins_with("offers L"):
			offers += int(rarity[key])
	assert_eq(offers, int(rarity.get("offers_total", 0)), "per-level offers add up to the total")


func test_every_planned_route_ends_at_the_final_node() -> void:
	var map: DungeonMapData = RouteSim.load_map()
	for run_seed: int in [1, 2]:
		var one: Dictionary = RouteSim.play_run(map, run_seed, "rarest", 0.0)
		var route: PackedStringArray = one["route"]
		assert_gt(route.size(), 0)
		var last: MapNodeData = map.get_node_data(StringName(route[route.size() - 1]))
		assert_true(last != null and last.is_final, "route %s ends at the final node" % ">".join(route))
		assert_gte(int(one["combat_nodes_total"]), 1)


func test_the_sim_plays_the_rooms_the_game_builds_for_a_run_seed() -> void:
	var map: DungeonMapData = RouteSim.load_map()
	for run_seed: int in [1, 2, 3]:
		assert_eq(RunState.start(map, CombatSim.load_starter_deck(), 40, run_seed).rng.seed, run_seed, "the run's rng seed is the run seed")
		for node: MapNodeData in map.nodes:
			if node.recipe == null:
				continue
			var fights: Dictionary = RouteSim.node_fights(node, run_seed)
			var built: RoomBuilder.Built = RoomBuilder.build(node, node.next.size(), run_seed)
			assert_not_null(built, "%s builds with run seed %d" % [node.id, run_seed])
			if built == null:
				continue
			# One guard per link; the final room has no exits, its one "guard" is the boss.
			var guards: int = 1 if node.is_final else node.next.size()
			assert_eq((fights["guards"] as Dictionary).size(), guards, "%s: a guard per link (the boss in the final room)" % node.id)
			assert_eq((fights["optionals"] as Array).size(), built.plan.optional_picks.size(), "%s: the same optional enemies" % node.id)
			built.layout.free()
