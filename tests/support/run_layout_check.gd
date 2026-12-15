extends SceneTree
## Layout checker CLI for room authors (see tests/support/room_layout_check.gd for the rules). Exit code 1 on any problem.
##   godot --headless --path . -s tests/support/run_layout_check.gd -- <node_id>
##       a node of data/dungeon/abyss_map.tscn: its own `room`, its kind, links, level, well_spot
##   godot --headless --path . -s tests/support/run_layout_check.gd -- <layout.tscn> <kind> <links> [level] [well_spot]
##       kind: combat | cauldron | campfire | altar | shop | final; links: number of exit doors (final: 0)
## The checker is loaded at runtime: a -s script is compiled before the project's class cache is used by name here.

const CHECK_PATH := "res://tests/support/room_layout_check.gd"
const MAP_PATH := "res://data/dungeon/abyss_map.tscn"
const KINDS: Dictionary = {"combat": 0, "cauldron": 1, "campfire": 2, "altar": 3, "shop": 4, "final": 0}


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("usage: -- <node_id>  |  -- <layout.tscn> <kind> <links> [level] [well_spot]")
		quit(2)
		return
	var check: GDScript = load(CHECK_PATH)
	var map: DungeonMapData
	var node: MapNodeData
	var layout: PackedScene
	if args.size() == 1:
		map = DungeonLayout.build(load(MAP_PATH) as PackedScene)
		node = map.get_node_data(StringName(args[0]))
		if node == null:
			printerr("no node '%s' in %s" % [args[0], MAP_PATH])
			quit(2)
			return
		layout = node.room
		if layout == null:
			print("PROBLEM: node '%s' sets no room of its own (using the catalog room to check anyway)" % node.id)
			layout = (load("res://data/dungeon/room_catalog.tres") as DungeonRoomCatalog).scene_for(node)
	else:
		layout = load(args[0]) as PackedScene
		var kind_name: String = args[1].to_lower()
		if layout == null or not KINDS.has(kind_name) or args.size() < 3:
			printerr("bad arguments: <layout.tscn> <kind> <links> [level] [well_spot]")
			quit(2)
			return
		map = DungeonMapData.new()
		node = MapNodeData.new()
		node.id = &"cli_node"
		node.kind = KINDS[kind_name]
		node.is_final = kind_name == "final"
		node.level = int(args[3]) if args.size() > 3 else 2
		if args.size() > 4:
			node.well_spot = NodePath(args[4])
		map.nodes.append(node)
		for i: int in int(args[2]):
			var target := MapNodeData.new()
			target.id = StringName("cli_next_%d" % i)
			target.kind = MapNodeData.Kind.COMBAT
			target.level = node.level + 1
			node.next.append(target.id)
			map.nodes.append(target)
	await process_frame # the root is busy during _initialize: nodes added now are not ready yet
	var problems: Array[String] = check.call("check", layout, node, map)
	for p: String in problems:
		print("PROBLEM: ", p)
	print("layout check %s: %d problem(s)" % [node.id, problems.size()])
	quit(1 if not problems.is_empty() else 0)
