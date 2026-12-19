extends Node
## Photographs the enemy patrol (windowed, NOT headless): a stitched room, the witch put 4.5 m from an optional enemy
## in the open, enemies moving. Saves `patrol_<n>.png` at fixed times: the idle wait, the chase, the touch.
##   $GODOT --path . res://tools/rooms/shoot_patrol.tscn -- <out_dir> [node_id=<a level 2 node>] [run_seed=1]

const ROOM_WORLD: PackedScene = preload("res://features/dungeon/world/room_world.tscn")
const SETTINGS: DungeonSettings = preload("res://data/dungeon/dungeon_settings.tres")
const TIME_LIMIT := 60.0
const SHOT_FRAMES: Array[int] = [30, 100, 150, 200]


func _ready() -> void:
	get_tree().create_timer(TIME_LIMIT).timeout.connect(func() -> void: get_tree().quit(3))
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "/tmp"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var run_seed: int = int(args[2]) if args.size() > 2 else 1
	var map: DungeonMapData = MapBuilder.build(load(MapGenerationSettings.DEFAULT_PATH) as MapGenerationSettings, run_seed).map
	var node: MapNodeData = map.get_node_data(StringName(args[1])) if args.size() > 1 else null
	if node == null:
		for candidate: MapNodeData in map.nodes:
			if candidate.level == 2 and candidate.recipe != null:
				node = candidate
	var next: Array[MapNodeData] = map.get_next_nodes(node.id)
	var built: RoomBuilder.Built = RoomBuilder.build(node, next.size(), run_seed)
	var settings: DungeonSettings = SETTINGS.duplicate() as DungeonSettings
	settings.grace_seconds = 0.1
	var world: RoomWorld = ROOM_WORLD.instantiate() as RoomWorld
	add_child(world)
	world.load_layout(built.layout, node, next, settings)
	await get_tree().process_frame
	var chosen: WorldEnemy = null
	for found: Node in world.get_layout().find_all(WorldEnemy):
		var enemy := found as WorldEnemy
		if enemy.resolved_behavior() == WorldEnemy.Behavior.ROAM and enemy.visible:
			chosen = enemy
			break
	if chosen == null:
		printerr("no roaming enemy in the room")
		get_tree().quit(1)
		return
	# Stand 4.5 m south of it (towards the camera); a wall in between would hide her, so try the four sides.
	var spot: Vector3 = chosen.global_position
	for offset: Vector3 in [Vector3(0, 0, 4.5), Vector3(4.5, 0, 0), Vector3(-4.5, 0, 0), Vector3(0, 0, -4.5)]:
		world.teleport_witch(spot + offset)
		break
	world.set_exploring(true)
	world.enemies_move = true
	for frame: int in SHOT_FRAMES.back() + 1:
		await get_tree().physics_frame
		if SHOT_FRAMES.has(frame):
			var path: String = "%s/patrol_%d.png" % [out_dir, frame]
			get_viewport().get_texture().get_image().save_png(path)
	print("shoot_patrol: chased=%s, enemy moved %.2f m" % [chosen.is_chasing(), chosen.global_position.distance_to(spot)])
	get_tree().quit(0)
