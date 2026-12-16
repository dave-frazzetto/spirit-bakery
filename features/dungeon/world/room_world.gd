class_name RoomWorld
extends Node3D
## One explorable dungeon room in 3D (Explorable Abyss SDD 3-7, 9-11): the witch
## (keyboard), Obi following her, the tilted follow camera, light, and the room
## layout instanced from the catalog. It reports what happens (encounters, doors,
## pentagram, centrepiece, gathering) with signals; the dungeon host decides what
## they mean. Rules (enemies alive, doors, grace, fights) live in [RoomRules].
## The world never moves by itself: only the witch's input (and Obi following), the
## fight line-up at the start of a fight and the fight movements asked for by the combat stage.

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
## What the interact action would do right now changed: "gather", "use", "approach", or "" when nothing is in reach (the touch
## controls show their interact button only while there is something to do).
signal interaction_changed(verb: String)
## The witch approached the room's sacrificial well (interact in reach; also once it is spent).
signal well_approached(well: SacrificialWell)

const FEATURE_SCENE: PackedScene = preload("res://features/dungeon/world/centrepiece.tscn")

## Room shown when the scene runs on its own (F6).
@export var preview_layout: PackedScene
## Settings used when [method load_room] gets none.
@export var default_settings: DungeonSettings
## How the witch, Obi and the enemies line up when a fight starts (spacing, free floor, badge width).
@export var fight_layout: FightLayoutSettings
## The sacrificial well placed where a node's [member MapNodeData.well_spot] names a gathering spot.
@export var well_scene: PackedScene

@onready var _witch: WorldWitch = %Witch
@onready var _obi: WorldObi = %Obi
@onready var _camera: FollowCamera = %Camera
@onready var _layout_slot: Node3D = %LayoutSlot
@onready var _prompt: Label3D = %InteractPrompt
@onready var _sun: DirectionalLight3D = get_node_or_null(^"Sun") as DirectionalLight3D
@onready var _environment: WorldEnvironment = get_node_or_null(^"Environment") as WorldEnvironment
## The world's own light levels, scaled per room.
var _sun_energy: float = 1.0
var _ambient_energy: float = 1.0

var _layout: RoomLayout
var _rules: RoomRules = RoomRules.new()
var _exploring: bool = false
var _enemies: Array[WorldEnemy] = []
var _spots: Array[GatheringSpot] = []
var _doors: Array[ExitDoor] = []
var _centrepiece: Centrepiece
var _pentagram: Pentagram
var _well: SacrificialWell
var _touch_stamp: Dictionary[WorldEnemy, int] = {}
var _touch_counter: int = 0
var _inside_door: int = -1
var _on_pentagram: bool = false
var _pending_load: Array = []
var _line_tween: Tween
## The stage of the running fight (its spawned actors are freed when the fight ends).
var _combat_stage: WorldCombatStage
var _interaction_verb: String = ""
## The icons of what the spot in reach gives (a child of the prompt), and the ingredient lookup for the gathered float.
var _prompt_icons: GatherIcons
var _shown_spot: GatheringSpot
var _shown_presses: int = -1
var _shown_verb: String = ""
## Hidden enemies waiting for the witch (enemy -> [ground radius in metres, pop-in seconds]).
var _ambushes: Dictionary[WorldEnemy, Vector2] = {}
## Revealed ambushers still popping in: seconds left before their fight may start (so it is framed at full size).
var _ambush_pops: Dictionary[WorldEnemy, float] = {}
var _fall_tween: Tween
## Names of the enemies of the loaded room beaten so far (saved with the run, see [method snapshot_state]).
var _defeated: Array[StringName] = []


func _ready() -> void:
	_camera.target = _witch
	_obi.target = _witch
	_prompt.visible = false
	_prompt_icons = GatherIcons.new()
	_prompt_icons.position = Vector3(0, 0.55, 0)
	_prompt.add_child(_prompt_icons)
	if _sun != null:
		_sun_energy = _sun.light_energy
	if _environment != null and _environment.environment != null:
		# A copy: room light scaling must not change the scene's shared Environment resource.
		_environment.environment = _environment.environment.duplicate() as Environment
		_ambient_energy = _environment.environment.ambient_light_energy
	if not _pending_load.is_empty():
		var args: Array = _pending_load
		_pending_load = []
		load_room(args[0], args[1], args[2], args[3])
	elif preview_layout != null:
		_load_preview_if_empty.call_deferred()


func _physics_process(delta: float) -> void:
	_step(delta)
	var verb: String = _interaction_verb if _prompt.visible else ""
	if verb != _shown_verb:
		_shown_verb = verb
		interaction_changed.emit(verb)


## What the interact action would do right now ("gather", "use", or "" when nothing is in reach).
func get_interaction() -> String:
	return _shown_verb


func _step(delta: float) -> void:
	if _layout == null or not _exploring:
		_prompt.visible = false
		return
	_rules.tick(delta)
	_check_ambushes(delta)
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
	_defeated.clear()
	_rules = RoomRules.new(settings if settings != null else default_settings)
	var instance: Node = layout.instantiate()
	_layout = instance as RoomLayout
	if _layout == null:
		push_error("RoomWorld: room layout root must be a RoomLayout")
		instance.free()
		return
	_place_well(node)
	_doors.assign(_layout.find_all(ExitDoor))
	_spots.assign(_layout.find_all(GatheringSpot))
	var centrepieces: Array[Node] = _layout.find_all(Centrepiece)
	_centrepiece = centrepieces[0] as Centrepiece if not centrepieces.is_empty() else null
	if _centrepiece == null and node != null and node.is_perk():
		_centrepiece = _place_feature(node)
	var pentagrams: Array[Node] = _layout.find_all(Pentagram)
	_pentagram = pentagrams[0] as Pentagram if not pentagrams.is_empty() else null
	_enemies.clear()
	for found: Node in _layout.find_all(WorldEnemy):
		var enemy := found as WorldEnemy
		if enemy.role == RoomRules.Role.GUARD and enemy.door_slot >= next_nodes.size() and not _is_dead_end(enemy.door_slot):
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
	_apply_light(_layout.light_scale)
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


## Hides [param enemy] (of the loaded room) until the witch comes within [param radius] metres of it on the
## ground: then it appears with a [param pop_seconds] pop-in and its fight starts as soon as the pop-in ends
## (through [signal encounter_triggered], honouring grace and a running fight; the fight is framed on the
## full-size actors). Rooms without ambushes are unchanged.
func set_ambush(enemy: WorldEnemy, radius: float, pop_seconds: float = 0.25) -> void:
	if enemy == null or not _enemies.has(enemy):
		return
	_ambushes[enemy] = Vector2(radius, pop_seconds)
	enemy.hide_for_ambush()


func is_ambush_pending(enemy: WorldEnemy) -> bool:
	return _ambushes.has(enemy)


## The witch and Obi drop from [param height] metres above where they stand onto it, in [param seconds]
## (<= 0: they are simply there). The camera holds the landing view meanwhile, so they fall into it from
## the top of the screen. Awaitable.
func play_fall_in(height: float, seconds: float) -> void:
	_camera.snap()
	if _fall_tween != null and _fall_tween.is_valid():
		_fall_tween.kill()
	var witch_to: Vector3 = _witch.global_position
	var obi_to: Vector3 = _obi.global_position
	if seconds <= 0.0 or height <= 0.0 or not is_inside_tree():
		_land(witch_to, obi_to)
		return
	_camera.hold()
	_obi.following = false
	_witch.global_position = witch_to + Vector3.UP * height
	_obi.global_position = obi_to + Vector3.UP * height
	_fall_tween = create_tween().set_parallel()
	_fall_tween.tween_property(_witch, ^"global_position", witch_to, seconds) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	# Obi floats down a beat behind her.
	_fall_tween.tween_property(_obi, ^"global_position", obi_to, seconds * 1.2) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).set_delay(seconds * 0.1)
	await _fall_tween.finished
	if is_inside_tree():
		_land(witch_to, obi_to)


func _land(witch_to: Vector3, obi_to: Vector3) -> void:
	_witch.global_position = witch_to
	_witch.stop()
	_obi.global_position = obi_to
	_obi.resume_following()
	_camera.snap()


## Turns the witch's input (and touches, doors, interaction) on or off.
func set_exploring(enabled: bool) -> void:
	_exploring = enabled
	_witch.input_enabled = enabled
	if not enabled:
		_witch.stop()
		_prompt.visible = false


func is_exploring() -> bool:
	return _exploring


## Lines the fight up and frames it (QoL SDD: fight layout): the witch, Obi and [param enemy]'s actors
## glide into one tidy row on the nearest open floor ([method plan_fight_line]) while the camera glides to
## frame them, feet to head, in the open space of the combat overlay ([member CameraSettings.frame_rect]).
## Obi stays in the row until [method finish_fight]. Awaitable; [param seconds] <= 0 jumps.
func frame_fight(enemy: WorldEnemy, seconds: float) -> void:
	_witch.stop()
	var actors: Array[PlaceholderBillboard] = _line_actors(enemy)
	var targets: Array[Vector3] = []
	if enemy != null:
		targets = plan_fight_line(enemy)
	if not targets.is_empty():
		_obi.following = false
		_move_into_line(actors, targets, seconds)
	else:
		# No open floor fits the row (or no group): nobody moves, the camera frames them where they stand.
		for actor: PlaceholderBillboard in actors:
			targets.append(actor.global_position)
	await _camera.frame_points(_frame_points(actors, targets), seconds)


## Where the witch, Obi and [param enemy]'s actors (in this order, enemies front to back) stand for the
## fight: one row on the ground, allies on the left, the group on the right, centred on the open floor
## nearest to the middle between the witch and the group that fits the row plus a margin (walls, props,
## doors and other enemies stay clear) and that the witch can glide to without crossing a solid, spread until no two combat badges of the same band (allies'
## badges hang under their feet, enemies' stand on their heads) overlap on screen once framed. When the
## spread row fits nowhere the last row that did fit is used; empty when no row fits at all (nobody moves).
func plan_fight_line(enemy: WorldEnemy) -> Array[Vector3]:
	var s: FightLayoutSettings = fight_layout if fight_layout != null else FightLayoutSettings.new()
	var actors: Array[PlaceholderBillboard] = _line_actors(enemy)
	var enemy_count: int = actors.size() - FightFormation.FIRST_ENEMY_INDEX
	var witch_xz := Vector2(_witch.global_position.x, _witch.global_position.z)
	var group_xz := Vector2(enemy.global_position.x, enemy.global_position.z)
	var preferred: Vector2 = (witch_xz + group_xz) * 0.5
	var walkable: Array[Rect2] = _floor_rects()
	var solids: Array[Rect2] = []
	var obstacles: Array[Rect2] = _obstacle_rects(enemy, solids)
	var ally: float = s.ally_spacing
	var foe: float = s.enemy_spacing * enemy.get_size_scale()
	var fitted: Array[Vector3] = []
	for attempt: int in s.spread_iterations + 1:
		var offsets: Array[float] = FightFormation.slot_offsets(enemy_count, ally, foe, s.group_gap)
		var centre: Vector2 = _clear_centre(preferred, offsets, s, walkable, obstacles, solids, witch_xz)
		if centre == Vector2.INF:
			break
		var targets: Array[Vector3] = []
		for x: float in offsets:
			targets.append(Vector3(centre.x + x, 0.0, centre.y))
		fitted = targets
		if attempt == s.spread_iterations:
			break
		var factor: float = _badge_spread(actors, targets, s)
		if factor <= 1.0:
			break
		ally *= factor * 1.05
		foe *= factor * 1.05
	return fitted


## Eases the camera back to following the witch. Awaitable.
func release_camera(seconds: float) -> void:
	await _camera.release(seconds)


## Screen positions (viewport pixels) of [param enemy]'s actors, around their middle. Empty when none is
## in front of the camera.
func screen_points_of(enemy: WorldEnemy) -> Array[Vector2]:
	var points: Array[Vector2] = []
	if enemy == null:
		return points
	for actor: PlaceholderBillboard in enemy.get_actors():
		if not is_instance_valid(actor):
			continue
		var at: Vector3 = actor.get_top_global(-actor.get_block_height() * 0.5)
		if not _camera.is_position_behind(at):
			points.append(_camera.unproject_position(at))
	return points


func make_combat_stage(enemy: WorldEnemy) -> CombatStage:
	var actors: Array[PlaceholderBillboard] = enemy.get_actors() if enemy != null else ([] as Array[PlaceholderBillboard])
	_combat_stage = WorldCombatStage.new(_camera, _witch.get_visual(), _obi.get_visual(), actors)
	return _combat_stage


## Ends the running fight. Won: the group disappears for good and the door or
## corridor it blocked opens. Any end restarts the grace period.
func finish_fight(enemy: WorldEnemy, won: bool) -> void:
	if _combat_stage != null:
		_combat_stage.free_spawned()
		_combat_stage = null
	if enemy == null:
		return
	if _line_tween != null and _line_tween.is_valid():
		_line_tween.kill()
	_obi.resume_following()
	var id: StringName = enemy.get_enemy_id()
	if _rules.get_active_fight() == id:
		_rules.end_fight(won)
	else:
		if won:
			_rules.defeat(id)
		_rules.start_grace()
	if won:
		_defeated.append(id)
		enemy.return_actors()
		enemy.vanish()
		_enemies.erase(enemy)
		_touch_stamp.erase(enemy)
	else:
		enemy.restore_look()
	_refresh_gates()


## The loaded room's changing state, for the save: presses left of every gathering spot (by path inside the layout)
## and the names of the beaten enemies. Layout content itself is rebuilt from the scene.
func snapshot_state() -> Dictionary:
	var spots: Dictionary = {}
	if _layout != null:
		for spot: GatheringSpot in _spots:
			spots[String(_layout.get_path_to(spot))] = spot.get_presses_left()
	var beaten: Array[String] = []
	for id: StringName in _defeated:
		beaten.append(String(id))
	return {"spots": spots, "defeated": beaten}


## Applies [method snapshot_state] data to the freshly loaded room. Entries the layout no longer has are ignored.
func restore_state(state: Dictionary) -> void:
	if _layout == null:
		return
	var spots: Dictionary = state.get("spots", {})
	for key: Variant in spots:
		var spot := _layout.get_node_or_null(NodePath(String(key))) as GatheringSpot
		if spot != null:
			spot.set_presses_left(int(spots[key]))
	for enemy_name: Variant in state.get("defeated", []):
		for enemy: WorldEnemy in _enemies.duplicate():
			if enemy.get_enemy_id() == StringName(enemy_name):
				_rules.defeat(enemy.get_enemy_id())
				_defeated.append(enemy.get_enemy_id())
				_ambushes.erase(enemy)
				_ambush_pops.erase(enemy)
				enemy.vanish()
				_enemies.erase(enemy)
				_touch_stamp.erase(enemy)
	_refresh_gates()


## Starts the fight with the enemy named [param enemy_id] at once, without grace, ambush pop-in or the
## [signal encounter_triggered] signal (a resumed fight). Returns the enemy, or null when the room has none by that name.
func begin_fight_now(enemy_id: StringName) -> WorldEnemy:
	for enemy: WorldEnemy in _enemies:
		if enemy.get_enemy_id() == enemy_id:
			_ambushes.erase(enemy)
			_ambush_pops.erase(enemy)
			if not enemy.visible:
				enemy.reveal(0.0)
			_rules.begin_fight(enemy_id)
			_witch.stop()
			return enemy
	return null


## Darkens the room's well for good (it was fed).
func mark_well_spent() -> void:
	if _well != null:
		_well.set_spent(true)


## Screen position (viewport pixels) of the well's lip, where its blood drops start.
func well_screen_point() -> Vector2:
	if _well == null or _camera.is_position_behind(_well.get_lip_global()):
		return get_viewport().get_visible_rect().size * 0.5
	return _camera.unproject_position(_well.get_lip_global())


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


func get_well() -> SacrificialWell:
	return _well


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
		_float_gain(spot, bundle)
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


## Approaches the room's well. Returns true when well_approached was emitted.
func approach_well() -> bool:
	if _well == null:
		return false
	well_approached.emit(_well)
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


#region Fight line-up
## The witch's, Obi's and [param enemy]'s actors, in slot order (see [FightFormation]).
func _line_actors(enemy: WorldEnemy) -> Array[PlaceholderBillboard]:
	var actors: Array[PlaceholderBillboard] = [_witch.get_visual(), _obi.get_visual()]
	if enemy != null:
		actors.append_array(enemy.get_actors())
	return actors


## Feet and heads of [param actors] once they stand at [param targets].
func _frame_points(actors: Array[PlaceholderBillboard], targets: Array[Vector3]) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for i: int in mini(actors.size(), targets.size()):
		if actors[i] == null:
			continue
		points.append(targets[i])
		points.append(targets[i] + (actors[i].get_top_global() - actors[i].global_position))
	return points


## The row's centre: the comfortable margin first, then the smallest; the witch (at [param witch_xz]) must
## reach her slot in a straight glide past no solid. [constant Vector2.INF] when the row fits nowhere.
func _clear_centre(preferred: Vector2, offsets: Array[float], s: FightLayoutSettings, walkable: Array[Rect2],
		obstacles: Array[Rect2], solids: Array[Rect2], witch_xz: Vector2) -> Vector2:
	var witch_offset := Vector2(offsets[FightFormation.WITCH_INDEX], 0.0)
	for margin: float in [s.comfort_margin, s.min_margin]:
		var area: Rect2 = FightFormation.footprint(offsets, s.half_depth, margin)
		var centre: Vector2 = FightFormation.choose_anchor(preferred, area, walkable, obstacles, s.search_radius,
				s.search_step, witch_xz, witch_offset, solids)
		if centre != Vector2.INF:
			return centre
	return Vector2.INF


## How much the row must widen so the badges of each band stay apart once the camera frames it.
func _badge_spread(actors: Array[PlaceholderBillboard], targets: Array[Vector3], s: FightLayoutSettings) -> float:
	var cam: Vector3 = _camera.framing_position(_frame_points(actors, targets))
	var allies: Array[float] = []
	var foes: Array[float] = []
	for i: int in mini(actors.size(), targets.size()):
		if actors[i] == null:
			continue
		if i < FightFormation.FIRST_ENEMY_INDEX:
			allies.append(_camera.screen_point_from(cam, targets[i]).x)
		else:
			var top: Vector3 = targets[i] + (actors[i].get_top_global() - actors[i].global_position)
			foes.append(_camera.screen_point_from(cam, top).x)
	var gap: float = s.badge_width_px + s.badge_gap_px
	return maxf(FightFormation.spread_factor(allies, gap), FightFormation.spread_factor(foes, gap))


func _move_into_line(actors: Array[PlaceholderBillboard], targets: Array[Vector3], seconds: float) -> void:
	if _line_tween != null and _line_tween.is_valid():
		_line_tween.kill()
	var movers: Array[Node3D] = []
	for i: int in mini(actors.size(), targets.size()):
		# The witch and Obi move as a whole (body, trail); an enemy's actor moves inside its group.
		var mover: Node3D = _witch if i == 0 else (_obi if i == 1 else actors[i])
		movers.append(mover)
	if seconds <= 0.0 or not is_inside_tree():
		for i: int in movers.size():
			movers[i].global_position = targets[i]
		return
	_line_tween = create_tween().set_parallel()
	for i: int in movers.size():
		_line_tween.tween_property(movers[i], ^"global_position", targets[i], seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## The ground patches of the layout as rectangles (x, z). Without any, the whole plane is floor.
func _floor_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if _layout != null:
		for found: Node in _layout.find_all(GroundPatch):
			var patch := found as GroundPatch
			var half := Vector3(patch.size.x * 0.5, 0.0, patch.size.y * 0.5)
			rects.append(_xz_rect(patch.global_transform * AABB(-half, half * 2.0)))
	if rects.is_empty():
		rects.append(Rect2(-1e6, -1e6, 2e6, 2e6))
	return rects


## Everything the row must keep clear of (x, z): solid bodies (walls, props, closed doors, other enemies)
## and the triggers that watch the witch (doors, pentagram, enemy and reach areas), except [param skip]'s.
## The solid ones alone are also added to [param solids].
func _obstacle_rects(skip: Node, solids: Array[Rect2]) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if _layout != null:
		_collect_obstacles(_layout, skip, rects, solids)
	return rects


func _collect_obstacles(node: Node, skip: Node, rects: Array[Rect2], solids: Array[Rect2]) -> void:
	if node == skip:
		return
	var body := node as CollisionObject3D
	if body != null:
		var area := body as Area3D
		var solid: bool = area == null and (body.collision_layer & WorldLayers.SOLID) != 0
		var blocks: bool = solid \
				or (area != null and area.monitoring and (area.collision_mask & WorldLayers.WITCH) != 0)
		if blocks:
			for child: Node in body.get_children(true):
				var col := child as CollisionShape3D
				if col != null and col.shape != null and not col.disabled:
					var rect: Rect2 = _xz_rect(col.global_transform * col.shape.get_debug_mesh().get_aabb())
					rects.append(rect)
					if solid:
						solids.append(rect)
	for child: Node in node.get_children(true):
		_collect_obstacles(child, skip, rects, solids)


static func _xz_rect(box: AABB) -> Rect2:
	return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
#endregion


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


func _check_ambushes(delta: float) -> void:
	if _ambushes.is_empty():
		return
	var at := Vector2(_witch.global_position.x, _witch.global_position.z)
	for enemy: WorldEnemy in _ambushes.keys():
		if not is_instance_valid(enemy) or not _enemies.has(enemy):
			_ambushes.erase(enemy)
			_ambush_pops.erase(enemy)
			continue
		var ambush: Vector2 = _ambushes[enemy]
		if not _ambush_pops.has(enemy):
			if at.distance_to(Vector2(enemy.global_position.x, enemy.global_position.z)) > ambush.x:
				continue
			enemy.reveal(ambush.y)
			_ambush_pops[enemy] = ambush.y
		# The fight waits for the pop-in: framing reads the actors' size, which grows from almost nothing.
		_ambush_pops[enemy] -= delta
		if _ambush_pops[enemy] > 0.0:
			continue
		var touched: Array[StringName] = [enemy.get_enemy_id()]
		# Grace (or a running fight) delays the fight; the enemy stays revealed and is tried again next frame.
		if _start_fight(_rules.pick_encounter(touched)):
			_ambushes.erase(enemy)
			_ambush_pops.erase(enemy)
			return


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
			best_dist = d
			best = _centrepiece
	if _well != null and _well.is_in_reach(_witch):
		var d: float = _well.global_position.distance_to(_witch.global_position)
		if d < best_dist:
			best = _well
	if best == null:
		_prompt.visible = false
		_shown_spot = null
		return
	_prompt.visible = true
	_show_spot_icons(best as GatheringSpot)
	_prompt.global_position = best.global_position + Vector3(0, 2.0, 0.3)
	_interaction_verb = "gather" if best is GatheringSpot else ("approach" if best is SacrificialWell else "use")
	# Touch mode has an on-screen button for the action, so the prompt names no key.
	_prompt.text = _interaction_verb if InputMode.is_touch() else "E: " + _interaction_verb
	if Input.is_action_just_pressed(&"interact"):
		if best is GatheringSpot:
			harvest(best as GatheringSpot)
		elif best is SacrificialWell:
			approach_well()
		else:
			use_centrepiece()


## The prompt's icon row: what the spot gives per press (+N) and the presses left (xN); only for a gathering spot.
func _show_spot_icons(spot: GatheringSpot) -> void:
	if spot == null:
		_shown_spot = null
		_prompt_icons.show_entries([] as Array[IngredientData], PackedStringArray())
		return
	if spot == _shown_spot and spot.get_presses_left() == _shown_presses:
		return
	_shown_spot = spot
	_shown_presses = spot.get_presses_left()
	var ingredients: Array[IngredientData] = []
	var texts: PackedStringArray = []
	for part: IngredientAmount in spot.yields:
		if part != null and part.ingredient != null and part.amount > 0:
			ingredients.append(part.ingredient)
			texts.append("+%d" % part.amount)
	if not texts.is_empty():
		texts[texts.size() - 1] += "  x%d" % _shown_presses
	_prompt_icons.show_entries(ingredients, texts)


## A float over [param spot]: the icons of [param spot]'s last press with "+N", rising and fading.
func _float_gain(spot: GatheringSpot, bundle: Dictionary[StringName, int]) -> void:
	var ingredients: Array[IngredientData] = []
	var texts: PackedStringArray = []
	for part: IngredientAmount in spot.yields:
		if part != null and part.ingredient != null and bundle.has(part.ingredient.id) and not ingredients.has(part.ingredient):
			ingredients.append(part.ingredient)
			texts.append("+%d" % bundle[part.ingredient.id])
	if ingredients.is_empty():
		return
	var icons := GatherIcons.new()
	add_child(icons)
	icons.global_position = spot.global_position + Vector3(0, 3.0, 0.3)
	icons.show_entries(ingredients, texts)
	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(icons, ^"position:y", icons.position.y + 0.9, 1.0)
	tween.chain().tween_callback(icons.queue_free)


## Instances the node's feature (a [Centrepiece] of its kind) at the layout's [FeatureSpot], as a child of the spot.
## A combat or final node leaves the spot empty. Returns null (and reports) when a perk node's layout has no spot.
func _place_feature(node: MapNodeData) -> Centrepiece:
	var spots: Array[Node] = _layout.find_all(FeatureSpot)
	if spots.is_empty():
		push_error("RoomWorld: perk node '%s' has neither a Centrepiece nor a FeatureSpot in its layout" % node.id)
		return null
	var piece := FEATURE_SCENE.instantiate() as Centrepiece
	piece.kind = node.kind
	spots[0].add_child(piece)
	return piece


## Replaces the gathering spot that [param node]'s [member MapNodeData.well_spot] names with a sacrificial well
## (same place), whose id is the node's id.
func _place_well(node: MapNodeData) -> void:
	_well = null
	if node == null or node.well_spot.is_empty() or well_scene == null:
		return
	var spot: Node3D = _layout.get_node_or_null(node.well_spot) as Node3D
	if spot == null:
		push_error("RoomWorld: node '%s' has no well spot '%s' in its room" % [node.id, node.well_spot])
		return
	_well = well_scene.instantiate() as SacrificialWell
	_well.well_id = node.id
	_well.transform = spot.transform
	spot.get_parent().add_child(_well)
	spot.get_parent().remove_child(spot)
	spot.free()


## True when the layout's door for [param slot] is a dead-end prop door (it keeps its guard without a next room).
func _is_dead_end(slot: int) -> bool:
	for door: ExitDoor in _doors:
		if door.slot == slot and door.dead_end:
			return true
	return false


## Scales the sun and the ambient light for the room ([member RoomLayout.light_scale]).
func _apply_light(scale: float) -> void:
	if _sun != null:
		_sun.light_energy = _sun_energy * scale
	if _environment != null and _environment.environment != null:
		_environment.environment.ambient_light_energy = _ambient_energy * scale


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
	_ambushes.clear()
	_ambush_pops.clear()
	_spots.clear()
	_doors.clear()
	_centrepiece = null
	_pentagram = null
	_well = null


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
