extends Node
## How many of the parasite's eyes a room shows, per map level: loads one room a level for many run seeds. Use it after changing
## the shares (`data/dungeon/infection.tres`) or which drawings carry an eye.
##   $GODOT --headless --path . res://tools/rooms/infection_report.tscn -- [runs=20]
## Columns: rooms, decorations a room (pieces of wall, columns, props, finds; nothing the witch can use), eyes on them a room (average,
## fewest, most) and as a share of them, then the eyes under the floor's near edge a room. Ends with "done".

const ROOM_WORLD: PackedScene = preload("res://features/dungeon/world/room_world.tscn")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var runs: int = int(args[0]) if args.size() > 0 else 20
	var map_settings := load(MapGenerationSettings.DEFAULT_PATH) as MapGenerationSettings
	var world := ROOM_WORLD.instantiate() as RoomWorld
	add_child(world)
	world.enemies_move = false
	world.set_exploring(false)
	# Level -> [decorations, eyes on them, eyes at the edge] of each room.
	var rooms: Dictionary[int, Array] = {}
	for run_seed: int in range(1, runs + 1):
		var built_map: MapBuilder.Built = MapBuilder.build(map_settings, run_seed)
		if built_map == null:
			continue
		var node: MapNodeData = built_map.map.nodes[0]
		while node != null:
			var next: Array[MapNodeData] = built_map.map.get_next_nodes(node.id)
			var built: RoomBuilder.Built = RoomBuilder.build(node, next.size(), run_seed) if node.recipe != null else null
			if built != null:
				world.load_layout(built.layout, node, next, null)
			elif node.room != null:
				world.load_room(node.room, node, next, null)
			rooms.get_or_add(node.level, []).append(_count(world))
			await get_tree().process_frame
			node = next[run_seed % next.size()] if not next.is_empty() else null
	print("lvl  rooms  decorations   eyes  fewest  most   share  edge eyes")
	var levels: Array[int] = rooms.keys()
	levels.sort()
	for level: int in levels:
		var decorations: int = 0
		var edge: int = 0
		var eyes: Array[int] = []
		for room: Array in rooms[level]:
			decorations += int(room[0])
			eyes.append(int(room[1]))
			edge += int(room[2])
		var total: int = eyes.reduce(func(sum: int, n: int) -> int: return sum + n, 0)
		var many: float = eyes.size()
		print("%3d  %5d  %11.1f  %5.1f  %6d  %4d  %5.1f%%  %9.1f" % [level, eyes.size(), decorations / many, total / many,
				eyes.min(), eyes.max(), 100.0 * total / maxi(decorations, 1), edge / many])
	print("done")
	get_tree().quit()


## [decorations, eyes on them, eyes at the edge] of the loaded room.
func _count(world: RoomWorld) -> Array[int]:
	var walls: InnerWalls = world.get_inner_walls()
	var count: Array[int] = [walls.get_columns().size(), 0, 0]
	for mesh: MeshInstance3D in walls.get_walls() + ([walls.get_far_row()] as Array[MeshInstance3D]):
		count[0] += _quads(mesh)
	_walk(world, count)
	return count


func _walk(node: Node, count: Array[int]) -> void:
	if node.name == ParasiteEyes.NODE_NAME:
		count[2 if node.get_parent().get_parent() is FloorEdge else 1] += _quads(node as MeshInstance3D)
	elif node is FindPiece or (node.has_meta(SceneryLook.ART_META) and not (node.get_meta(SceneryLook.ART_META) as SceneryArt).usable):
		count[0] += 1
	for child: Node in node.get_children(true):
		_walk(child, count)


func _quads(mesh: MeshInstance3D) -> int:
	return (mesh.mesh as ArrayMesh).surface_get_array_len(0) / 6 if mesh != null and mesh.mesh is ArrayMesh else (1 if mesh != null else 0)
