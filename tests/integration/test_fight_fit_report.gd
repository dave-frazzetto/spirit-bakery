extends GutTest
## The fight fit report runs on a few nodes of the map without crashing and only names real formations.

func test_the_report_runs_on_the_first_nodes() -> void:
	var map: DungeonMapData = DungeonTestSupport.load_map()
	var rows: Array[Dictionary] = FightFitReport.run(map, 3, false)
	assert_false(rows.is_empty(), "the first nodes have enemy groups")
	for r: Dictionary in rows:
		assert_true(FightFormation.Variant.values().has(r["from_south_variant"]), "%s: a real variant" % r["enemy"])
		assert_true(FightFormation.Variant.values().has(r["from_spawn_variant"]), "%s: a real variant" % r["enemy"])
	assert_string_contains(FightFitReport.format(rows), "groups: %d" % rows.size())
