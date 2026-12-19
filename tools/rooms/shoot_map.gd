extends Node
## Photographs generated dungeon maps with the game's overview map (windowed, for the PR screenshots).
##   godot --always-on-top --path . res://tools/rooms/shoot_map.tscn -- <out_dir> [first_seed=1] [count=4]
## Writes map_<run seed>.png; the witch stands at the edge, so the first links show as reachable.

const SETTINGS_PATH := "res://data/dungeon/map_generation_settings.tres"
const OVERVIEW: PackedScene = preload("res://features/dungeon/ui/dungeon_overview.tscn")


func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	get_tree().create_timer(120.0).timeout.connect(func() -> void: get_tree().quit(3))
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/maps"
	var first: int = int(args[1]) if args.size() > 1 else 1
	var count: int = int(args[2]) if args.size() > 2 else 4
	DirAccess.make_dir_recursive_absolute(out)
	var s: MapGenerationSettings = load(SETTINGS_PATH) as MapGenerationSettings
	for run_seed: int in range(first, first + count):
		var built: MapBuilder.Built = MapBuilder.build(s, run_seed)
		var run: RunState = RunState.start(built.map, [] as Array[CardData], 40, run_seed)
		var overview: DungeonOverview = OVERVIEW.instantiate() as DungeonOverview
		add_child(overview)
		overview.show_run(run)
		for i: int in 6:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/map_%d.png" % [out, run_seed])
		print("shoot_map: run seed %d, map seed %d, attempts %d" % [run_seed, built.seed_value, built.attempts])
		overview.queue_free()
		await get_tree().process_frame
	get_tree().quit(0)
