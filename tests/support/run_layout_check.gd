extends SceneTree
## Layout checker CLI for room authors (see tests/support/room_layout_check.gd for the rules). Exit code 1 on any problem.
##   godot --headless --path . -s tests/support/run_layout_check.gd -- <edge|prologue>
##       the hand-made room of that map node, with its kind, links and level
##   godot --headless --path . -s tests/support/run_layout_check.gd -- <layout.tscn> <kind> <links> [level]
##       kind: start | cauldron | campfire | altar | shop | miniboss | final; links: number of exit doors (final: 0)
## The checker is loaded at runtime: a -s script is compiled before the project's class cache is used by name here.

const CHECK_PATH := "res://tests/support/room_layout_check.gd"
const KINDS: Dictionary = {"start": 0, "cauldron": 1, "campfire": 2, "altar": 3, "shop": 4, "miniboss": 5, "final": 4}


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("usage: -- <edge|prologue>  |  -- <layout.tscn> <kind> <links> [level]")
		quit(2)
		return
	var check: GDScript = load(CHECK_PATH)
	var map: DungeonMapData
	var node: MapNodeData
	var layout: PackedScene
	if args.size() == 1:
		match args[0]:
			"edge":
				map = MapBuilder.build(load(MapGenerationSettings.DEFAULT_PATH) as MapGenerationSettings, 1).map
				node = map.get_start_nodes()[0]
			"prologue":
				map = (load("res://data/dungeon/prologue.tres") as PrologueSettings).build_map()
				node = map.get_start_nodes()[0]
			_:
				printerr("no hand-made room '%s' (edge or prologue)" % args[0])
				quit(2)
				return
		layout = node.room
	else:
		layout = load(args[0]) as PackedScene
		var kind_name: String = args[1].to_lower()
		if layout == null or not KINDS.has(kind_name) or args.size() < 3:
			printerr("bad arguments: <layout.tscn> <kind> <links> [level]")
			quit(2)
			return
		map = DungeonMapData.new()
		node = MapNodeData.new()
		node.id = &"cli_node"
		node.kind = KINDS[kind_name]
		node.is_final = kind_name == "final"
		node.level = int(args[3]) if args.size() > 3 else 2
		map.nodes.append(node)
		for i: int in int(args[2]):
			var target := MapNodeData.new()
			target.id = StringName("cli_next_%d" % i)
			target.kind = MapNodeData.Kind.MINIBOSS
			target.level = node.level + 1
			node.next.append(target.id)
			map.nodes.append(target)
	await process_frame # the root is busy during _initialize: nodes added now are not ready yet
	var problems: Array[String] = check.call("check", layout, node, map)
	for p: String in problems:
		print("PROBLEM: ", p)
	print("layout check %s: %d problem(s)" % [node.id, problems.size()])
	quit(1 if not problems.is_empty() else 0)
