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


func test_every_planned_route_ends_at_the_final_node() -> void:
	var map: DungeonMapData = RouteSim.load_map()
	var catalog: DungeonRoomCatalog = RouteSim.load_catalog()
	for run_seed: int in [1, 2]:
		var one: Dictionary = RouteSim.play_run(map, catalog, run_seed, "rarest", 0.0)
		var route: PackedStringArray = one["route"]
		assert_gt(route.size(), 0)
		var last: MapNodeData = map.get_node_data(StringName(route[route.size() - 1]))
		assert_true(last != null and last.is_final, "route %s ends at the final node" % ">".join(route))
		assert_gte(int(one["combat_nodes_total"]), 1)
