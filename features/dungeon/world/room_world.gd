class_name RoomWorld
extends Node3D
## One explorable dungeon room in 3D (Explorable Abyss SDD 3-7, 9-11): the witch
## (keyboard), Obi following her, the tilted follow camera, light, and the room
## layout instanced from the catalog. It reports what happens (encounters, doors,
## pentagram, centrepiece, gathering) with signals; the dungeon host decides what
## they mean. Rules (enemies alive, doors, grace, fights) live in [RoomRules].
## The world never moves by itself: only the witch's input (and Obi following) and
## the fight movements asked for by the combat stage.

## A fight starts: the witch walked into [param enemy] (outside grace, no fight running).
signal encounter_triggered(enemy: WorldEnemy)
## The witch walked through the open exit door [param slot] (index into the node's next list).
signal door_entered(slot: int)
## The witch stepped on the active pentagram (final room, boss beaten).
signal pentagram_entered
## The witch used the perk centrepiece.
signal centrepiece_used(kind: MapNodeData.Kind)
## One press on a gathering spot gave [param bundle] (ingredient id -> count).
signal gathered(bundle: Dictionary[StringName, int])

## Room shown when the scene runs on its own (F6).
@export var preview_layout: PackedScene
## Settings used when [method load_room] gets none.
@export var default_settings: DungeonSettings

@onready var _witch: WorldWitch = %Witch
@onready var _obi: WorldObi = %Obi
@onready var _camera: FollowCamera = %Camera
@onready var _layout_slot: Node3D = %LayoutSlot
@onready var _prompt: Label3D = %InteractPrompt

var _layout: RoomLayout
var _rules: RoomRules = RoomRules.new()
var _exploring: bool = false
var _enemies: Array[WorldEnemy] = []
var _spots: Array[GatheringSpot] = []
var _doors: Array[ExitDoor] = []
var _centrepiece: Centrepiece
var _pentagram: Pentagram
var _touch_stamp: Dictionary[WorldEnemy, int] = {}
var _touch_counter: int = 0
var _inside_door: int = -1
var _on_pentagram: bool = false
var _pending_load: Array = []


func _ready() -> void:
	_camera.target = _witch
	_obi.target = _witch
	_prompt.visible = false
	if not _pending_load.is_empty():
		var args: Array = _pending_load
		_pending_load = []
		load_room(args[0], args[1], args[2], args[3])
	elif preview_layout != null:
		_load_preview_if_empty.call_deferred()


func _physics_process(delta: float) -> void:
	if _layout == null or not _exploring:
		_prompt.visible = false
		return
	_rules.tick(delta)
	_check_touches()
	# A touch may have started a fight this frame: nothing else may happen in it.
	if not _exploring or _rules.is_fight_active():
		_prompt.visible = false
		return
	_check_doors()
	_check_pentagram()
	_check_interaction()


#region Host API
## Replaces the room: instances [param layout], applies the node's guard / optional
## encounter overrides, hides doors (and drops their guards) beyond
## [code]next_nodes.size()[/code], labels doors with the next nodes' icons, places the
## witch and Obi at the spawn, snaps the camera and starts the grace period.
## Exploring stays as it was; the host turns it on.
func load_room(layout: PackedScene, node: MapNodeData, next_nodes: Array[MapNodeData], settings: DungeonSettings) -> void:
	if not is_node_ready():
		_pending_load = [layout, node, next_nodes, settings]
		return
	_clear_layout()
	_rules = RoomRules.new(settings if settings != null else default_settings)
	var instance: Node = layout.instantiate()
	_layout = instance as RoomLayout
	if _layout == null:
		push_error("RoomWorld: room layout root must be a RoomLayout")
		instance.free()
		return
	_doors.assign(_layout.find_all(ExitDoor))
	_spots.assign(_layout.find_all(GatheringSpot))
	var centrepieces: Array[Node] = _layout.find_all(Centrepiece)
	_centrepiece = centrepieces[0] as Centrepiece if not centrepieces.is_empty() else null
	var pentagrams: Array[Node] = _layout.find_all(Pentagram)
	_pentagram = pentagrams[0] as Pentagram if not pentagrams.is_empty() else null
	_enemies.clear()
	for found: Node in _layout.find_all(WorldEnemy):
		var enemy := found as WorldEnemy
		if enemy.role == RoomRules.Role.GUARD and enemy.door_slot >= next_nodes.size():
			enemy.get_parent().remove_child(enemy)
			enemy.free()
			continue
		var override: EncounterData = _override_for(enemy, node)
		if override != null:
			enemy.encounter = override
		var slot: int = enemy.door_slot if enemy.role == RoomRules.Role.GUARD else -1
		_rules.add_enemy(enemy.get_enemy_id(), enemy.role, slot)
		_enemies.append(enemy)
	_layout_slot.add_child(_layout)
	for door: ExitDoor in _doors:
		if door.slot >= 0 and door.slot < next_nodes.size():
			door.set_destination(next_nodes[door.slot])
		else:
			door.set_unused()
	_refresh_gates()
	_witch.global_position = _layout.get_spawn_position() * Vector3(1, 0, 1)
	_witch.stop()
	_obi.place_near(_witch.global_position)
	_camera.snap()
	_touch_stamp.clear()
	_inside_door = -1
	_on_pentagram = false
	_rules.start_grace()


## Turns the witch's input (and touches, doors, interaction) on or off.
func set_exploring(enabled: bool) -> void:
	_exploring = enabled
	_witch.input_enabled = enabled
	if not enabled:
		_witch.stop()
		_prompt.visible = false


func is_exploring() -> bool:
	return _exploring


## Glides the camera to frame the witch, Obi and [param enemy]'s group, feet to head, in the open
## space of the combat overlay ([member FollowCamera.frame_rect]). Nobody moves. Awaitable.
func frame_fight(enemy: WorldEnemy, seconds: float) -> void:
	var actors: Array[PlaceholderBillboard] = [_witch.get_visual(), _obi.get_visual()]
	if enemy != null:
		actors.append_array(enemy.get_actors())
	var points: Array[Vector3] = []
	for actor: PlaceholderBillboard in actors:
		if actor != null:
			points.append(actor.global_position)
			points.append(actor.get_top_global())
	await _camera.frame_points(points, seconds)


## Eases the camera back to following the witch. Awaitable.
func release_camera(seconds: float) -> void:
	await _camera.release(seconds)


func make_combat_stage(enemy: WorldEnemy) -> CombatStage:
	var actors: Array[PlaceholderBillboard] = enemy.get_actors() if enemy != null else ([] as Array[PlaceholderBillboard])
	return WorldCombatStage.new(_camera, _witch.get_visual(), _obi.get_visual(), actors)


## Ends the running fight. Won: the group disappears for good and the door or
## corridor it blocked opens. Any end restarts the grace period.
func finish_fight(enemy: WorldEnemy, won: bool) -> void:
	if enemy == null:
		return
	var id: StringName = enemy.get_enemy_id()
	if _rules.get_active_fight() == id:
		_rules.end_fight(won)
	else:
		if won:
			_rules.defeat(id)
		_rules.start_grace()
	if won:
		enemy.vanish()
		_enemies.erase(enemy)
		_touch_stamp.erase(enemy)
	else:
		enemy.restore_look()
	_refresh_gates()


## Greys out the centrepiece after its perk was used.
func mark_centrepiece_spent() -> void:
	if _centrepiece != null:
		_centrepiece.set_spent(true)
#endregion


#region Test API (also usable by the host)
func get_witch() -> WorldWitch:
	return _witch


func get_obi() -> WorldObi:
	return _obi


func get_camera() -> FollowCamera:
	return _camera


func get_layout() -> RoomLayout:
	return _layout


## Enemies still standing in the room.
func get_enemies() -> Array[WorldEnemy]:
	return _enemies.duplicate()


func get_gathering_spots() -> Array[GatheringSpot]:
	return _spots.duplicate()


## Every door of the layout, used or not.
func get_doors() -> Array[ExitDoor]:
	return _doors.duplicate()


func get_door(slot: int) -> ExitDoor:
	for door: ExitDoor in _doors:
		if door.slot == slot:
			return door
	return null


func get_centrepiece() -> Centrepiece:
	return _centrepiece


func get_pentagram() -> Pentagram:
	return _pentagram


func get_rules() -> RoomRules:
	return _rules


## As if the witch touched [param enemy]: honours grace and a running fight.
## Returns true when the fight started (encounter_triggered was emitted).
func trigger_encounter(enemy: WorldEnemy) -> bool:
	if enemy == null:
		return false
	var touched: Array[StringName] = [enemy.get_enemy_id()]
	return _start_fight(_rules.pick_encounter(touched))


## One press on [param spot]: emits gathered with the bundle (if any) and returns it.
func harvest(spot: GatheringSpot) -> Dictionary[StringName, int]:
	var bundle: Dictionary[StringName, int] = spot.harvest() if spot != null else ({} as Dictionary[StringName, int])
	if not bundle.is_empty():
		gathered.emit(bundle)
	return bundle


## Goes through door [param slot] if it is open. Returns true when door_entered was emitted.
func enter_door(slot: int) -> bool:
	var door: ExitDoor = get_door(slot)
	if door == null or not door.is_used() or not door.is_open():
		return false
	door_entered.emit(slot)
	return true


## Uses the centrepiece. Returns true when centrepiece_used was emitted.
func use_centrepiece() -> bool:
	if _centrepiece == null:
		return false
	centrepiece_used.emit(_centrepiece.kind)
	return true


## Steps on the pentagram if it is active. Returns true when pentagram_entered was emitted.
func enter_pentagram() -> bool:
	if _pentagram == null or not _pentagram.is_active():
		return false
	pentagram_entered.emit()
	return true


func teleport_witch(pos: Vector3) -> void:
	_witch.global_position = Vector3(pos.x, 0.0, pos.z)
	_witch.stop()
	_obi.place_near(_witch.global_position)
	_camera.snap()
#endregion


func _override_for(enemy: WorldEnemy, node: MapNodeData) -> EncounterData:
	if node == null:
		return null
	match enemy.role:
		RoomRules.Role.GUARD:
			return _entry(node.guard_encounters, enemy.door_slot)
		RoomRules.Role.BOSS:
			return _entry(node.guard_encounters, 0)
		_:
			return _entry(node.optional_encounters, enemy.optional_slot)


static func _entry(list: Array[EncounterData], index: int) -> EncounterData:
	if index < 0 or index >= list.size():
		return null
	return list[index]


func _start_fight(id: StringName) -> bool:
	if id == &"":
		return false
	var enemy: WorldEnemy = null
	for candidate: WorldEnemy in _enemies:
		if candidate.get_enemy_id() == id:
			enemy = candidate
	if enemy == null:
		return false
	_rules.begin_fight(id)
	_witch.stop()
	encounter_triggered.emit(enemy)
	return true


func _check_touches() -> void:
	var touching: Array[WorldEnemy] = []
	for enemy: WorldEnemy in _enemies:
		if enemy.is_touching(_witch):
			if not _touch_stamp.has(enemy):
				_touch_counter += 1
				_touch_stamp[enemy] = _touch_counter
			touching.append(enemy)
		else:
			_touch_stamp.erase(enemy)
	if touching.is_empty():
		return
	touching.sort_custom(func(a: WorldEnemy, b: WorldEnemy) -> bool: return _touch_stamp[a] < _touch_stamp[b])
	var ids: Array[StringName] = []
	for enemy: WorldEnemy in touching:
		ids.append(enemy.get_enemy_id())
	_start_fight(_rules.pick_encounter(ids))


func _check_doors() -> void:
	var inside: int = -1
	for door: ExitDoor in _doors:
		if door.is_witch_inside(_witch):
			inside = door.slot
	if inside != -1 and inside != _inside_door:
		_inside_door = inside
		door_entered.emit(inside)
		return
	_inside_door = inside


func _check_pentagram() -> void:
	var on: bool = _pentagram != null and _pentagram.is_witch_inside(_witch)
	if on and not _on_pentagram:
		_on_pentagram = true
		pentagram_entered.emit()
		return
	_on_pentagram = on


func _check_interaction() -> void:
	var best: Node3D = null
	var best_dist: float = INF
	for spot: GatheringSpot in _spots:
		if not spot.is_depleted() and spot.is_in_reach(_witch):
			var d: float = spot.global_position.distance_to(_witch.global_position)
			if d < best_dist:
				best_dist = d
				best = spot
	if _centrepiece != null and not _centrepiece.is_spent() and _centrepiece.is_in_reach(_witch):
		var d: float = _centrepiece.global_position.distance_to(_witch.global_position)
		if d < best_dist:
			best = _centrepiece
	if best == null:
		_prompt.visible = false
		return
	_prompt.visible = true
	_prompt.global_position = best.global_position + Vector3(0, 2.0, 0.3)
	_prompt.text = "E: gather" if best is GatheringSpot else "E: use"
	if Input.is_action_just_pressed(&"interact"):
		if best is GatheringSpot:
			harvest(best as GatheringSpot)
		else:
			use_centrepiece()


func _refresh_gates() -> void:
	for door: ExitDoor in _doors:
		if door.is_used():
			door.set_open(_rules.is_door_open(door.slot))
	if _pentagram != null:
		_pentagram.set_active(_rules.is_pentagram_open())


func _clear_layout() -> void:
	if _layout != null:
		_layout_slot.remove_child(_layout)
		_layout.queue_free()
	_layout = null
	_enemies.clear()
	_spots.clear()
	_doors.clear()
	_centrepiece = null
	_pentagram = null


func _load_preview_if_empty() -> void:
	if _layout != null or preview_layout == null:
		return
	var next: Array[MapNodeData] = []
	for kind: MapNodeData.Kind in [MapNodeData.Kind.COMBAT, MapNodeData.Kind.CAMPFIRE]:
		var n := MapNodeData.new()
		n.kind = kind
		n.id = StringName("preview_%d" % next.size())
		next.append(n)
	load_room(preview_layout, null, next, default_settings)
	set_exploring(true)
