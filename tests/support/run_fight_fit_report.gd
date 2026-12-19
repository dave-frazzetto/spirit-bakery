extends SceneTree
## Prints the fight fit report (tests/support/fight_fit_report.gd): which formation every enemy group of the map takes.
##   godot --headless --path . -s tests/support/run_fight_fit_report.gd -- [run seed = 1: the map and rooms of that seed]
## Loaded at runtime: a -s script is compiled before the project's class cache is used by name here.

func _initialize() -> void:
	await process_frame # the root is busy during _initialize
	root.size = Vector2i(1920, 1080) # the headless window is 64x64, and the view takes its shape
	var report: GDScript = load("res://tests/support/fight_fit_report.gd")
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var settings: MapGenerationSettings = load(MapGenerationSettings.DEFAULT_PATH) as MapGenerationSettings
	var map: DungeonMapData = MapBuilder.build(settings, int(args[0]) if args.size() > 0 else 1).map
	var rows: Array = report.call("run", map)
	print(report.call("format", rows))
	quit(0)
