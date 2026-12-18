extends SceneTree
## Prints the fight fit report (tests/support/fight_fit_report.gd): which formation every enemy group of the map takes.
##   godot --headless --path . -s tests/support/run_fight_fit_report.gd
## Loaded at runtime: a -s script is compiled before the project's class cache is used by name here.

func _initialize() -> void:
	await process_frame # the root is busy during _initialize
	var report: GDScript = load("res://tests/support/fight_fit_report.gd")
	var map: DungeonMapData = DungeonLayout.build(load("res://data/dungeon/abyss_map.tscn") as PackedScene)
	var rows: Array = report.call("run", map)
	print(report.call("format", rows))
	quit(0)
