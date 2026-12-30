extends "res://tools/rooms/dungeon_scenery_probe.gd"
## Screenshot probe for the parasite's eyes (tools/web_shots): the place with the most eyes in a room of `&level=` 1 to 7,
## with all eyes open, halfway and closed, the witch behind an infected wall, and a fight with the eyes closed.
##   node tools/web_shots/run.mjs <out> tools/rooms/parasite_eye_probe.gd <png prefix> 1920x1080 "?level=3"


func run() -> void:
	var level: int = _level()
	var payload: Dictionary = {DungeonRun.KEY_MAP_SEED: RUN_SEED}
	if level > 1:
		payload[SceneRouter.KEY_SKIP_TO_LEVEL] = level
	var world: RoomWorld = await _open(payload)
	var eyes: Array[MeshInstance3D] = []
	_find_eyes(world, eyes)
	var at: Vector3 = _best_view(world, eyes)
	print("level %d: %d meshes of eyes, looking from %s" % [level, eyes.size(), at])
	_set_lids(false, 1.0)
	await _view(world, at, "eyes%d_open" % level)
	await _counts("eyes%d" % level)
	_set_lids(true, 0.0)
	await _view(world, at, "eyes%d_halfway" % level)
	_set_lids(true, 1.0)
	await _view(world, at, "eyes%d_closed" % level)
	for node: MeshInstance3D in eyes:
		if node.get_parent().name.begins_with("Column"):
			var foot: Vector3 = (node.get_parent() as Node3D).global_position
			await _view(world, foot + Vector3(0, 0, 1.6), "eyes%d_column" % level)
			break
	for node: MeshInstance3D in eyes:
		if node.get_parent().name.begins_with("Wall"):
			var middle: Vector3 = node.global_transform * node.mesh.get_aabb().get_center()
			await _view(world, Vector3(middle.x, 0, middle.z - 0.8), "eyes%d_behind" % level)
			break
	if not world.get_enemies().is_empty():
		await _fight(world, _boss_or_first(world), "eyes%d_fight" % level)


func _find_eyes(node: Node, into: Array[MeshInstance3D]) -> void:
	if node.name == ParasiteEyes.NODE_NAME:
		into.append(node as MeshInstance3D)
	for child: Node in node.get_children(true):
		_find_eyes(child, into)


## Every eye the same: [param shut] with [param closed_share] of the blink closed (0: halfway), or open.
func _set_lids(shut: bool, closed_share: float) -> void:
	for material: ShaderMaterial in ParasiteEyes.materials():
		material.set_shader_parameter(&"every_seconds", Vector2.ONE * 5000.0)
		material.set_shader_parameter(&"blink_seconds", 5000.0 if shut else 0.00001)
		material.set_shader_parameter(&"closed_share", closed_share)


## A place on the floor just before an eye, with as many others round it as there are.
func _best_view(world: RoomWorld, eyes: Array[MeshInstance3D]) -> Vector3:
	var floors: Array[Rect2] = _floor_rects(world)
	var places: Array[Vector3] = []
	for node: MeshInstance3D in eyes:
		places.append(node.global_transform * node.mesh.get_aabb().get_center())
	var best: Vector3 = world.get_witch().global_position
	var most: int = -1
	for place: Vector3 in places:
		var at := Vector3(place.x, 0, place.z + 1.6)
		if not floors.any(func(r: Rect2) -> bool: return r.grow(-0.6).has_point(Vector2(at.x, at.z))):
			continue
		var near: int = places.filter(func(p: Vector3) -> bool: return absf(p.x - at.x) < 6.0 and absf(p.z - at.z) < 4.0).size()
		if near > most:
			most = near
			best = at
	return best
