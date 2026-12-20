extends Node
## Room author screenshot tool (windowed, NOT headless): loads a room layout in a real RoomWorld and saves two PNGs:
## `<name>_overview.png` (top-down orthographic view of the whole layout) and `<name>_spawn.png` (what the game camera
## shows at the spawn). Exits by itself (and after [constant TIME_LIMIT] seconds whatever happens).
##   $GODOT --always-on-top --path . res://tools/rooms/shoot_room.tscn -- <layout.tscn> <out_dir> [kind=miniboss] [links=2] [level=2]
##   $GODOT --always-on-top --path . res://tools/rooms/shoot_room.tscn -- stitch <out_dir> <node_id> [run_seed=1]
## The second form builds the stitched room of a node of the dungeon map generated from the run seed (its recipe); the node ids
## depend on the seed: an unknown id lists the map's.
## kind: start | cauldron | campfire | altar | shop | miniboss | final (a perk kind places its feature at the FeatureSpot).

const ROOM_WORLD: PackedScene = preload("res://features/dungeon/world/room_world.tscn")
const SETTINGS: DungeonSettings = preload("res://data/dungeon/dungeon_settings.tres")
const TIME_LIMIT := 60.0
const KINDS: Dictionary = {"start": 0, "cauldron": 1, "campfire": 2, "altar": 3, "shop": 4, "miniboss": 5, "final": 4}
const PADDING := 6.0
const MAX_CLOSEUPS := 4


func _ready() -> void:
	get_tree().create_timer(TIME_LIMIT).timeout.connect(func() -> void: get_tree().quit(3))
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("usage: -- <layout.tscn> <out_dir> [kind=miniboss] [links=2] [level=2]")
		get_tree().quit(2)
		return
	var stitching: bool = args[0] == "stitch"
	var layout: PackedScene = null if stitching else load(args[0]) as PackedScene
	if layout == null and not stitching:
		printerr("cannot load %s" % args[0])
		get_tree().quit(2)
		return
	var out_dir: String = args[1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var node := MapNodeData.new()
	var next: Array[MapNodeData] = []
	var built: RoomBuilder.Built = null
	var base: String = ""
	if stitching:
		var run_seed: int = int(args[3]) if args.size() > 3 else 1
		var built_map: MapBuilder.Built = MapBuilder.build(load(MapGenerationSettings.DEFAULT_PATH) as MapGenerationSettings, run_seed)
		var map: DungeonMapData = built_map.map if built_map != null else null
		node = map.get_node_data(StringName(args[2])) if map != null and args.size() > 2 else null
		if node == null or node.recipe == null:
			var ids: PackedStringArray = []
			if map != null:
				for n: MapNodeData in map.nodes:
					ids.append(String(n.id))
			printerr("no stitched node '%s' in the map of run seed %d (nodes: %s)" % [args[2] if args.size() > 2 else "", run_seed, ", ".join(ids)])
			get_tree().quit(2)
			return
		next = map.get_next_nodes(node.id)
		built = RoomBuilder.build(node, next.size(), run_seed)
		if built == null:
			printerr("no stitched room for %s with run seed %d" % [node.id, run_seed])
			get_tree().quit(1)
			return
		base = "stitched_%s_%d" % [node.id, run_seed]
		print("shoot_room: %s, room seed %d, attempt %d, %d sections" % [base, built.seed_value, built.attempts, built.plan.placed.size()])
	else:
		var kind_name: String = args[2].to_lower() if args.size() > 2 else "miniboss"
		var links: int = int(args[3]) if args.size() > 3 else 2
		node.id = &"shoot_node"
		if not KINDS.has(kind_name):
			printerr("unknown kind '%s': %s" % [kind_name, ", ".join(KINDS.keys())])
			get_tree().quit(2)
			return
		node.kind = KINDS[kind_name]
		node.is_final = kind_name == "final"
		node.level = int(args[4]) if args.size() > 4 else 2
		if not node.is_final:
			for i: int in links:
				var target := MapNodeData.new()
				target.id = StringName("shoot_next_%d" % i)
				target.level = node.level + 1
				next.append(target)
		base = args[0].get_file().get_basename()
	var world: RoomWorld = ROOM_WORLD.instantiate() as RoomWorld
	world.preview_layout = null
	add_child(world)
	if built != null:
		world.load_layout(built.layout, node, next, SETTINGS)
	else:
		world.load_room(layout, node, next, SETTINGS)
	var root_layout: RoomLayout = world.get_layout()
	if root_layout == null:
		printerr("the layout did not load")
		get_tree().quit(1)
		return
	await _frames(8)
	_save("%s/%s_spawn.png" % [out_dir, base])
	if built != null:
		await _prop_closeups(world, root_layout, out_dir, base)
	# Top-down orthographic overview of everything the layout holds.
	var box: Array[Vector2] = _collect_bounds(root_layout)
	var lo: Vector2 = box[0]
	var hi: Vector2 = box[1]
	var centre: Vector2 = (lo + hi) * 0.5
	var size: Vector2 = (hi - lo) + Vector2.ONE * PADDING * 2.0
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(size.y, size.x * 9.0 / 16.0)
	cam.near = 0.5
	cam.far = 300.0
	add_child(cam)
	cam.global_position = Vector3(centre.x, 100.0, centre.y)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	cam.current = true
	await _frames(8)
	_save("%s/%s_overview.png" % [out_dir, base])
	print("shoot_room: wrote %s_spawn.png and %s_overview.png in %s" % [base, base, out_dir])
	get_tree().quit(0)


## Stitched rooms: the witch walks up to the first few cosmetic props and the game camera photographs each
## (`<name>_prop1.png` ...), so a prop can be judged where it stands.
func _prop_closeups(world: RoomWorld, root_layout: RoomLayout, out_dir: String, base: String) -> void:
	var props: Array[Node] = root_layout.find_all(PlaceholderBillboard)
	var shown: int = 0
	for prop_node: Node in props:
		if shown >= MAX_CLOSEUPS:
			break
		var prop := prop_node as Node3D
		world.teleport_witch(prop.global_position + Vector3(0.0, 0.0, 2.2))
		await _frames(40)
		shown += 1
		_save("%s/%s_prop%d.png" % [out_dir, base, shown])
		print("shoot_room: prop %d is %s" % [shown, prop.name])


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _save(path: String) -> void:
	var image: Image = get_viewport().get_texture().get_image()
	var err: Error = image.save_png(path)
	if err != OK:
		printerr("cannot save %s (%d)" % [path, err])


## Ground x/z bounds of the layout: every Node3D in it (ground patches, walls, doors, enemies, spots).
func _collect_bounds(root: Node) -> Array[Vector2]:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for child: Node in n.get_children():
			stack.append(child)
		if n is Node3D and n != root:
			var p: Vector3 = (n as Node3D).global_position
			lo = lo.min(Vector2(p.x, p.z))
			hi = hi.max(Vector2(p.x, p.z))
	if not lo.is_finite():
		return [Vector2(-10, -10), Vector2(10, 10)]
	return [lo, hi]

