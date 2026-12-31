extends SceneTree
## Writes the round floor of the boss's arena, `features/dungeon/world/round_arena.tscn`: the rows and wall blocks that
## [RoundFloor] gives for a radius. Run it again to change the size, then move what the section `boss_sanctum.tscn`
## joins to it (the corridor ends where the radius does) and raise the section library's version:
##   godot --headless --path . -s tools/rooms/build_round_arena.gd -- [radius=14] [opening=6]

const PATH := "res://features/dungeon/world/round_arena.tscn"
const WALL_HEIGHT := 0.7


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var arena: Node3D = Node3D.new()
	arena.name = "RoundArena"
	arena.set_script(load("res://features/dungeon/world/round_arena.gd"))
	arena.set(&"radius", float(args[0]) if args.size() > 0 else 14.0)
	arena.set(&"opening_width", float(args[1]) if args.size() > 1 else 6.0)
	var shape: RoundFloor = RoundFloor.make(Vector2.ZERO, arena.get(&"radius"), float(arena.get(&"opening_width")) * 0.5)
	var floors: Node3D = _folder(arena, "Floor")
	for rect: Rect2 in shape.strips():
		var patch := MeshInstance3D.new()
		patch.set_script(load("res://core/world/ground_patch.gd"))
		patch.name = "Row%d" % (floors.get_child_count() + 1)
		patch.set(&"size", rect.size)
		_add(patch, floors, arena, rect)
	var walls: Node3D = _folder(arena, "Walls")
	for rect: Rect2 in shape.wall_blocks():
		var block := StaticBody3D.new()
		block.set_script(load("res://core/world/wall_block.gd"))
		block.name = "Block%d" % (walls.get_child_count() + 1)
		block.collision_mask = 0
		block.set(&"size", Vector3(rect.size.x, WALL_HEIGHT, rect.size.y))
		block.set(&"drawn", false)
		_add(block, walls, arena, rect)
	var scene := PackedScene.new()
	scene.pack(arena)
	var error: Error = ResourceSaver.save(scene, PATH)
	print("%s: %d rows, %d blocks (%s)" % [PATH, floors.get_child_count(), walls.get_child_count(), error_string(error)])
	arena.free()
	quit(0 if error == OK else 1)


func _folder(arena: Node3D, folder_name: String) -> Node3D:
	var folder := Node3D.new()
	folder.name = folder_name
	arena.add_child(folder)
	folder.owner = arena
	return folder


func _add(node: Node3D, folder: Node3D, arena: Node3D, rect: Rect2) -> void:
	node.position = Vector3(rect.get_center().x, 0.0, rect.get_center().y)
	folder.add_child(node)
	node.owner = arena
