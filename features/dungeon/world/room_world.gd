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
## The witch pressed interact on the pentagram while it is yellow (final room): the boss is beaten and it takes her home, or
## he still waits under it ([method RoomRules.is_boss_waiting]) and the host summons him ([method begin_summon]).
signal pentagram_used
## The witch pressed interact on the small pentagram where she arrived ([WayHome]): the host asks whether she goes home.
signal way_home_used
## The witch used the perk centrepiece.
signal centrepiece_used(kind: MapNodeData.Kind)
## A press on a [GatheringSpot], or the [HiddenIngredient] she walked onto ([param source], null once it is gone), is
## granted: [param bundle] (ingredient id -> count). Unanimated, at the press;
## animated ([member animate_gathering]), when the spot's reaction ends ([param animated] true: the host may fly the
## icons from it, see [method gather_screen_point]) or when a flush hands it over early ([param animated] false:
## a fight starts, exploring stops, the room is left, or the host flushes before a save).
signal gathered(bundle: Dictionary[StringName, int], source: Node3D, animated: bool)
## What the interact action would do right now changed: "gather", "use", "talk", "approach", "go home", or "" when nothing is in reach (the touch
## controls show their interact button only while there is something to do).
signal interaction_changed(verb: String)
## The witch approached the room's sacrificial well (interact in reach; also once it is spent).
signal well_approached(well: SacrificialWell)
## The witch came near the room's walk-in find, of [param kind], while exploring (once per room).
signal find_approached(kind: StringName)

const FEATURE_SCENE: PackedScene = preload("res://features/dungeon/world/centrepiece.tscn")
const WAY_HOME_SCENE: PackedScene = preload("res://features/dungeon/world/way_home.tscn")
const FRIEND_SCENE: PackedScene = preload("res://features/dungeon/world/freed_friend.tscn")
## How far in front of the camera [method warm_up_effects] draws, in metres.
const WARM_UP_DISTANCE := 3.0
## How far clear of a find's or a prop's box the witch is set after a fight that stood her in one, in metres.
const FOOT_PUSH_RADIUS := 0.4
## How far south of the boss the witch steps back when his fight finds no formation, in metres.
const STEP_BACK := 4.0
## How far the camera may move back at most to take in the whole summon, in metres.
const SUMMON_VIEW_BACK := 10.0
const VIGNETTE_SHADER: Shader = preload("res://features/dungeon/world/abyss_vignette.gdshader")

## Room shown when the scene runs on its own (F6).
@export var preview_layout: PackedScene
## Settings used when [method load_room] gets none.
@export var default_settings: DungeonSettings
## How the witch, Obi and the enemies line up when a fight starts (spacing, free floor, badge width).
@export var fight_layout: FightLayoutSettings
## The home shot and hop-in of a fight (empty: the shared `data/world/fight_camera_settings.tres`).
@export var fight_camera_settings: FightCameraSettings
## The dark mist walls the low fight camera sees round the room in a depth fight (empty: none).
@export var abyss_backdrop: AbyssBackdropSettings
## The biomes a room can have; each room takes one from its map node ([DungeonBiomes]). Empty: the layout's own plain
## pieces in an empty void.
@export var biome_library: DungeonBiomeLibrary:
	set(value):
		biome_library = value
		biomes = value.biomes.duplicate() if value != null else ([] as Array[DungeonBiome])
## The parasite's share of the drawings by depth (empty: every drawing is clean).
@export var infection: InfectionSettings
## The sacrificial well placed where a node's [member MapNodeData.well_spot] names a gathering spot.
@export var well_scene: PackedScene
## How the boss comes up out of the pentagram (empty: he is simply there).
@export var boss_summon: BossSummonSettings
## The gathering reactions (empty: the shared `data/dungeon/gather_fx_settings.tres`).
@export var gather_fx_settings: GatherFxSettings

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

## The biome of the loaded room, and its parts (set by [method _use_biome] on every load).
var _biome: DungeonBiome
## What [member biome_library] lists (tests set their own).
var biomes: Array[DungeonBiome] = []
## The map level of the loaded room (1 without a node).
var _level: int = 1
## How the abyss looks: light, fog, stone floors, the cave round the room, the vignette.
var abyss_look: AbyssLook
## The dark fog lying where the walls are (empty: the walls stay drawn and there is no fog).
var edge_fog: EdgeFogSettings
## The drawn floor tiles (empty, or nothing drawn in it: the look's flagstones).
var floor_tiles: FloorTileSet
## The drawings of the walls and giant pillars inside the room (empty: the walls' plain boxes).
var inner_walls: InnerWallSet

var _layout: RoomLayout
var _rules: RoomRules = RoomRules.new()
var _exploring: bool = false
## Enemies idle, wander and chase while the witch explores (the dungeon host turns it off for its instant test mode and
## the prologue). Off, every group stands where the layout put it, as before.
var enemies_move: bool = false
## Gathering plays its reactions (Obi's move, the spot's shake, particles and sound) and grants each press when its
## reaction ends (the dungeon host turns it on in real play). Off (tests, sims, instant mode) a press is granted at once.
var animate_gathering: bool = false
## Presses waiting for their reaction to end (animated gathering only).
var _grants: GatherGrants = GatherGrants.new()
## The pooled gathering effects, made at the first animated press.
var _gather_fx: GatherFx
## The effects drawn by [method warm_up_effects] (null outside it).
var _warm_up_holder: Node3D
## The room's own lamps, off while the warm-up draws, and the warm-up's one lamp.
var _warm_up_dimmed: Array[OmniLight3D] = []
var _warm_up_lamp: OmniLight3D
## Obi's gathering move (a hop, a rise, or the hop over to a barrel and back); null when he is not doing one.
var _obi_move: Tween
var _obi_busy: bool = false
var _enemies: Array[WorldEnemy] = []
var _spots: Array[GatheringSpot] = []
## What lies in the tall grass of the loaded room (null: nothing).
var _hidden_ingredient: HiddenIngredient
var _doors: Array[ExitDoor] = []
var _centrepiece: Centrepiece
var _pentagram: Pentagram
## The small pentagram where she arrives (null: the room has none), and when a press on it counts.
var _way_home: Pentagram
var _way_home_rules := WayHome.new()
var _well: SacrificialWell
var _find: WalkInFind
var _find_told: bool = false
## The marked way to the boss (null in every other room), and what moves the exploring camera back in his arena.
var _approach: BossApproach
var _pull_back: CameraPullBack
var _touch_stamp: Dictionary[WorldEnemy, int] = {}
var _touch_counter: int = 0
var _inside_door: int = -1
## The dark circle under the pentagram (made with [member boss_summon]) and the scene of the summon while it plays.
var _summon_circle: SummonCircle
var _boss_scream: AudioStreamPlayer
var _summon_tween: Tween
var _pending_load: Array = []
## The fight camera (home shot, release); built in [method _ready].
var _fight_rig: FightCameraRig
## The staging of the running fight: its plan, the group it was made for, and whether the party faces away.
var _fight_plan: FightPlan
var _staged_enemy: WorldEnemy
var _party_turned: bool = false
## The stage of the running fight (its spawned actors are freed when the fight ends).
var _combat_stage: WorldCombatStage
var _interaction_verb: String = ""
## The icons of what the spot in reach gives (a child of the prompt), and the ingredient lookup for the gathered float.
var _shown_verb: String = ""
## Hidden enemies waiting for the witch (enemy -> [ground radius in metres, pop-in seconds]).
var _ambushes: Dictionary[WorldEnemy, Vector2] = {}
## Revealed ambushers still popping in: seconds left before their fight may start (so it is framed at full size).
var _ambush_pops: Dictionary[WorldEnemy, float] = {}
var _fall_tween: Tween
## Fades of the running fight (SDD 9, D7): bystander enemy groups and view-blocking props, and the mist walls.
var _fader: FightFader
var _backdrop: AbyssBackdrop
var _cave: CaveBackdrop
## The fog over the loaded room's walls and its drawn floor; children of the world, not of the layout, so a fight
## never scans them as props.
var _fog: EdgeFog
var _floor_dressing: FloorDressing
## The drawn walls and giant pillars inside the room, and what makes a pillar see-through when it hides something.
var _inner_walls: InnerWalls
var _pillar_sight: PillarSight
## The seed the floor of the loaded room is laid from (its floor's shape).
var _scenery_seed: int = 0
var _vignette: CanvasLayer
var _vignette_material: ShaderMaterial
## What dresses a room besides its floor, walls and fog, and what they were last told. Children of the world too.
var _air: BiomeAir
var _clusters: ClusterField
var _floor_edge: FloorEdge
var _boss_gloom: BossGloom
var _scenery_context: SceneryContext
var _faded_bystanders: Array[Node3D] = []
var _faded_props: Array[Node3D] = []
## Props that may fade, found once per room (see [method _ensure_fade_cache]); the candidates' boxes, flat, with the
## index of the prop each belongs to.
var _prop_units: Array[Node3D] = []
var _prop_candidates: Array[FightOcclusion.Candidate] = []
var _prop_of_candidate: Array[int] = []
var _fade_cache_ready: bool = false
## Names of the enemies of the loaded room beaten so far (saved with the run, see [method snapshot_state]).
var _defeated: Array[StringName] = []


func _ready() -> void:
	_fight_rig = FightCameraRig.new(_camera, fight_camera_settings)
	_fader = FightFader.new(self)
	_backdrop = AbyssBackdrop.new()
	add_child(_backdrop)
	_backdrop.configure(abyss_backdrop)
	_cave = CaveBackdrop.new()
	add_child(_cave)
	_fog = EdgeFog.new()
	_fog.name = &"EdgeFog"
	add_child(_fog)
	_floor_dressing = FloorDressing.new()
	_floor_dressing.name = &"FloorDressing"
	add_child(_floor_dressing)
	_inner_walls = InnerWalls.new()
	_inner_walls.name = &"InnerWalls"
	add_child(_inner_walls)
	_air = BiomeAir.new()
	_air.is_fighting = func() -> bool: return _rules.is_fight_active()
	_clusters = ClusterField.new()
	_floor_edge = FloorEdge.new()
	_boss_gloom = BossGloom.new()
	for part: Node in [_air, _clusters, _floor_edge, _boss_gloom]:
		add_child(part)
	if boss_summon != null:
		_summon_circle = SummonCircle.new(boss_summon)
		add_child(_summon_circle)
		_boss_scream = AudioStreamPlayer.new()
		_boss_scream.name = &"BossScream"
		_boss_scream.bus = &"SFX"
		add_child(_boss_scream)
	_pillar_sight = PillarSight.new(self)
	FightFader.prewarm(_camera)
	_camera.target = _witch
	_camera.pull_back = _camera_extra
	_obi.target = _witch
	_prompt.visible = false
	# No glow tints a character (enemies set it themselves).
	_witch.get_visual().glow_proof = true
	_obi.get_visual().glow_proof = true
	GroundShadow.attach(_witch.get_visual())
	GroundShadow.attach(_obi.get_visual())
	if _environment != null and _environment.environment != null:
		# A copy: room light scaling must not change the scene's shared Environment resource.
		_environment.environment = _environment.environment.duplicate() as Environment
	if _sun != null:
		_sun_energy = _sun.light_energy
	if _environment != null and _environment.environment != null:
		_ambient_energy = _environment.environment.ambient_light_energy
	_use_biome(null)
	InputMode.mode_changed.connect(_apply_glow)
	if not _pending_load.is_empty():
		var args: Array = _pending_load
		_pending_load = []
		load_layout(args[0], args[1], args[2], args[3])
	elif preview_layout != null:
		_load_preview_if_empty.call_deferred()


func _exit_tree() -> void:
	flush_gathering()
	_end_fade_staging(0.0)
	if _pillar_sight != null:
		_pillar_sight.clear()


func _physics_process(delta: float) -> void:
	for grant: GatherGrants.Grant in _grants.advance(delta):
		_grant(grant, true)
	_step(delta)
	if _layout != null:
		_pillar_sight.tick(delta, _camera.global_transform, _sight_targets)
	var verb: String = _interaction_verb if _prompt.visible else ""
	if verb != _shown_verb:
		_shown_verb = verb
		interaction_changed.emit(verb)


## What the interact action would do right now ("gather", "use", "talk", "approach", "go home", or "" when nothing is in reach).
func get_interaction() -> String:
	return _shown_verb


func _step(delta: float) -> void:
	if _layout == null or not _exploring:
		_prompt.visible = false
		return
	_rules.tick(delta)
	_check_ambushes(delta)
	_tick_enemies(delta)
	_check_touches()
	# A touch may have started a fight this frame: nothing else may happen in it.
	if not _exploring or _rules.is_fight_active():
		_prompt.visible = false
		return
	_check_doors()
	_check_find()
	if _hidden_ingredient != null and _hidden_ingredient.is_found_by(_witch):
		take_hidden_ingredient()
	_check_interaction()


#region Host API
## Replaces the room: instances [param layout], applies the node's guard / optional
## encounter overrides, hides doors (and drops their guards) beyond
## [code]next_nodes.size()[/code], labels doors with the next nodes' icons, places the
## witch and Obi at the spawn, snaps the camera and starts the grace period.
## Exploring stays as it was; the host turns it on.
func load_room(layout: PackedScene, node: MapNodeData, next_nodes: Array[MapNodeData], settings: DungeonSettings) -> void:
	if layout == null:
		push_error("RoomWorld: no room layout scene")
		return
	load_layout(layout.instantiate(), node, next_nodes, settings)


## Like [method load_room] with a layout that is already built (a stitched room from [RoomAssembler]). The room takes
## ownership of [param instance]. Every room carries its own encounters (on its enemies).
func load_layout(instance: Node, node: MapNodeData, next_nodes: Array[MapNodeData], settings: DungeonSettings) -> void:
	if not is_node_ready():
		_pending_load = [instance, node, next_nodes, settings]
		return
	end_fight_staging(true)
	_clear_layout()
	_defeated.clear()
	_rules = RoomRules.new(settings if settings != null else default_settings)
	_layout = instance as RoomLayout
	if _layout == null:
		push_error("RoomWorld: room layout root must be a RoomLayout")
		instance.free()
		return
	_use_biome(node)
	_place_well(node)
	var used_settings: DungeonSettings = settings if settings != null else default_settings
	var drops: IngredientDropSettings = used_settings.drops() if used_settings != null else IngredientDropSettings.load_default()
	_supply_substance = 0
	var finds: Array[Node] = _layout.find_all(WalkInFind)
	_find = finds[0] as WalkInFind if not finds.is_empty() else null
	_find_told = false
	for supply: Node in _layout.find_all(RecipeSupplySpots):
		var supply_spots := supply as RecipeSupplySpots
		supply_spots.build(DayCycle.book(), used_settings.substance if used_settings != null else null)
		_supply_substance = maxi(_supply_substance, supply_spots.substance_needed)
	_doors.assign(_layout.find_all(ExitDoor))
	_spots.assign(_layout.find_all(GatheringSpot))
	_roll_spots(drops, node.level if node != null else 1)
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
		var slot: int = enemy.door_slot if enemy.role == RoomRules.Role.GUARD else -1
		_rules.add_enemy(enemy.get_enemy_id(), enemy.role, slot, enemy.also_blocks if enemy.role == RoomRules.Role.GUARD else ([] as Array[int]))
		_enemies.append(enemy)
	# A gate builds its drawings as it enters the tree.
	for door: ExitDoor in _doors:
		if door.gate_set == null and _biome != null:
			door.gate_set = _biome.gates
	_layout_slot.add_child(_layout)
	if _pentagram != null:
		_hide_boss()
	if WayHome.is_in(node, used_settings):
		_place_way_home()
	_backdrop.fit_to(_floor_bounds())
	_apply_look_to_room()
	_apply_light(_layout.light_scale)
	for door: ExitDoor in _doors:
		if door.slot >= 0 and door.slot < next_nodes.size():
			door.set_destination(next_nodes[door.slot])
		else:
			door.set_unused()
	_read_way_to_boss()
	_build_scenery()
	_hide_ingredient(drops, node.level if node != null else 1)
	_refresh_gates()
	_witch.global_position = _layout.get_spawn_position() * Vector3(1, 0, 1)
	_witch.stop()
	_obi.place_near(_witch.global_position)
	_camera.snap()
	_touch_stamp.clear()
	_inside_door = -1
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
	_way_home_rules.rest()
	if not enabled:
		flush_gathering()
		_witch.stop()
		_prompt.visible = false


func is_exploring() -> bool:
	return _exploring


## Stages the fight (SDD 9) and frames it: the witch, Obi and [param enemy]'s actors hop into the formation
## [method plan_fight] chose while the camera glides to frame them, feet to head, in the open space of the combat
## overlay ([member CameraSettings.frame_rect]). In a depth formation the party faces away and the camera takes
## the still home shot behind it ([FightCameraRig]); in the flat row (or when nothing fits and nobody moves) the
## camera frames them with the follow lens ([method FightCameraRig.go_flat]). Either way the rig holds the camera, so a
## spawn or a death re-frames it ([method WorldCombatStage.play_shot]). Obi stays in the formation until
## [method release_camera]. Awaitable; [param seconds] <= 0 jumps.
func frame_fight(enemy: WorldEnemy, seconds: float) -> void:
	_witch.stop()
	_end_fade_staging(0.0)
	end_fight_staging(false)
	var actors: Array[PlaceholderBillboard] = _line_actors(enemy)
	_fight_plan = plan_fight(enemy) if enemy != null else FightPlan.new()
	_staged_enemy = enemy
	var targets: Array[Vector3] = _fight_plan.targets()
	if not targets.is_empty():
		_obi.following = false
		if _fight_plan.is_depth():
			_turn_party(true)
		_move_into_line(actors, targets, seconds)
	else:
		# No open floor fits any formation: nobody moves, the camera frames them where they stand.
		for actor: PlaceholderBillboard in actors:
			targets.append(actor.global_position)
	_face_enemies(targets)
	var layout: FightLayoutSettings = fight_layout if fight_layout != null else FightLayoutSettings.new()
	var lift: float = layout.badge_back_row_lift if _fight_plan.is_depth() and layout.enemy_badges_above else 0.0
	var points: Array[Vector3] = _frame_points(actors, targets, lift, _back_row_z(targets))
	var fade_seconds: float = minf(seconds, layout.fade_out_seconds) if seconds > 0.0 else 0.0
	_fight_rig.fit_warning_context = _fit_context(enemy)
	if _fight_plan.is_depth():
		var mirrored: bool = _fight_plan.variant == FightFormation.Variant.DEPTH_MIRRORED
		var home: FightCameraPose = _fight_rig.home_pose(points, mirrored)
		_apply_fades(enemy, actors, targets, home, layout, fade_seconds)
		_backdrop.show_for_fight(fade_seconds)
		await _fight_rig.go_home(points, mirrored, seconds)
	else:
		# The flat row keeps the follow lens: walls and gates stay solid.
		_apply_fades(enemy, actors, targets, null, layout, fade_seconds)
		await _fight_rig.go_flat(points, seconds)
	# The hops end inside [param seconds]; wait out any rounding so the fight starts with everyone settled.
	while is_inside_tree() and _any_hopping(actors):
		await get_tree().process_frame


## "room / encounter" of [param enemy]'s fight, named by the camera's cannot-fit warning.
func _fit_context(enemy: WorldEnemy) -> String:
	var room: String = String(_layout.name) if _layout != null else String(name)
	var encounter: String = "?"
	if enemy != null:
		encounter = enemy.encounter.resource_path.get_file() if enemy.encounter != null and not enemy.encounter.resource_path.is_empty() else String(enemy.name)
	return "room %s, encounter %s" % [room, encounter]


## The formation of [param enemy]'s fight (see [FightFormation.plan]): depth (two rows of enemies north of the
## party, mirrored when only that fits), else the flat row, else nobody moves. The formation sits on the open
## floor nearest to the middle between the witch and the group, with walls, props, doors and other enemies
## clear and the witch able to glide to her slot past no solid, spread until no two combat badges of the same
## band overlap on screen once framed.
func plan_fight(enemy: WorldEnemy) -> FightPlan:
	var request := FightPlanRequest.new()
	request.settings = fight_layout if fight_layout != null else FightLayoutSettings.new()
	request.enemy_count = enemy.get_actors().size()
	request.size_scale = enemy.get_size_scale()
	request.witch_xz = Vector2(_witch.global_position.x, _witch.global_position.z)
	var group_xz := Vector2(enemy.global_position.x, enemy.global_position.z)
	request.preferred = (request.witch_xz + group_xz) * 0.5
	if enemy.role == RoomRules.Role.BOSS:
		# He stays where he rose, on the pentagram.
		request.enemy_stays_at = group_xz
	request.walkable = _floor_rects()
	request.obstacles = _obstacle_rects(enemy, request.solids)
	var actors: Array[PlaceholderBillboard] = _line_actors(enemy)
	return FightFormation.plan(request, _badge_spread.bind(actors, request.settings))


## The running fight's formation variant ([enum FightFormation.Variant]); NONE when no fight is staged.
func get_fight_variant() -> int:
	return _fight_plan.variant if _fight_plan != null else FightFormation.Variant.NONE


## The running fight's plan, or null.
func get_fight_plan() -> FightPlan:
	return _fight_plan


## True while the party is turned away from the camera (a depth fight, until [method release_camera]).
func is_party_turned() -> bool:
	return _party_turned


## Drops the staging of a fight: stops every hop, forgets the plan, turns the party back and gives Obi back to
## following, and with [param reset_camera] snaps the camera to the follow view. Idempotent; every abnormal
## exit of a fight (abandoned, resumed, failed) calls it with [code]true[/code].
func end_fight_staging(reset_camera: bool) -> void:
	if reset_camera:
		_end_fade_staging(0.0)
		_stop_summon()
	if _combat_stage != null and reset_camera:
		_combat_stage.clear_shots()
		_combat_stage.show_familiar(true, 0.0)
	_stop_hops(_staged_enemy)
	_fight_plan = null
	_staged_enemy = null
	_turn_party(false)
	if reset_camera and _fight_rig != null:
		_fight_rig.reset()


## Eases the camera back to following the witch (position, tilt and field of view), after the party turns
## round and Obi follows again. Awaitable.
func release_camera(seconds: float) -> void:
	if _combat_stage != null:
		_combat_stage.clear_shots()
	# Everything fades back in beside the camera glide.
	var layout: FightLayoutSettings = fight_layout if fight_layout != null else FightLayoutSettings.new()
	_end_fade_staging(layout.fade_in_seconds if seconds > 0.0 else 0.0)
	_turn_party(false)
	if _fight_rig != null and _fight_rig.is_active():
		await _fight_rig.release(seconds)
	else:
		await _camera.release(seconds)
	if _fight_plan != null:
		end_fight_staging(false)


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
	var stage := WorldCombatStage.new(_camera, _witch.get_visual(), _obi.get_visual(), actors)
	var s: FightLayoutSettings = fight_layout if fight_layout != null else FightLayoutSettings.new()
	var plan: FightPlan = _fight_plan if enemy != null and enemy == _staged_enemy else null
	var depth: bool = plan != null and plan.is_depth()
	stage.enemy_badges_above = s.enemy_badges_above
	stage.below_feet_offset = s.badge_below_feet_depth if depth else s.badge_below_feet_row
	if depth:
		stage.spawn_places = plan.place_targets()
		stage.spawn_row_split_z = plan.world_row_split_z()
		stage.back_row_badge_lift = s.badge_back_row_lift if s.enemy_badges_above else 0.0
		stage.spawn_min_gap = s.spawn_place_gap
		stage.spawn_min_side = s.depth_enemy_spacing * enemy.get_size_scale() * plan.spacing_scale * 0.5
		var walkable: Array[Rect2] = _floor_rects()
		var solids: Array[Rect2] = []
		var obstacles: Array[Rect2] = _obstacle_rects(enemy, solids)
		stage.place_ok = func(p: Vector3) -> bool:
			return FightFormation.is_clear(Rect2(p.x - 0.4, p.z - 0.4, 0.8, 0.8), walkable, obstacles)
	# Without spawn places a spawn joins the end of the row, one row spacing out (the camera pulls back to fit).
	stage.spawn_row_step = s.enemy_spacing * (enemy.get_size_scale() if enemy != null else 1.0) * (plan.spacing_scale if plan != null else 1.0)
	stage.rig = _fight_rig
	stage.slide_enabled = s.badge_slide_enabled
	stage.slide_gap = Vector2(s.badge_slide_gap_x_px, s.badge_slide_gap_y_px)
	stage.slide_max = s.badge_slide_max_px
	stage.slide_rate = s.badge_slide_rate
	stage.slide_edge = s.badge_slide_edge_px
	stage.on_reframed = _refresh_fades.bind(stage)
	stage.camera_ok = _camera_clear
	stage.depth = depth
	stage.mirrored = plan != null and plan.variant == FightFormation.Variant.DEPTH_MIRRORED
	_combat_stage = stage
	return stage


## True when the fight camera is exactly on the held shot of the fight (depth or flat row; tests).
func is_camera_at_home() -> bool:
	return _fight_rig != null and _fight_rig.is_at_home()


## Ends the running fight. Won: the group disappears for good and the door or
## corridor it blocked opens. Any end restarts the grace period.
func finish_fight(enemy: WorldEnemy, won: bool) -> void:
	if _combat_stage != null:
		_combat_stage.clear_shots()
		_combat_stage.free_spawned()
		_combat_stage = null
	if enemy == null:
		return
	if enemy == _staged_enemy:
		# Hops and plan end here; a depth fight keeps the party facing away (and Obi in place) while the camera
		# is still behind it, until [method release_camera].
		_stop_hops(enemy)
		_fight_plan = null
		_staged_enemy = null
	if not _party_turned:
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
		if enemy.role == RoomRules.Role.BOSS:
			# Together with the pentagram turning yellow ([method _refresh_gates]).
			_boss_gloom.lift()
		enemy.return_actors()
		enemy.vanish()
		_enemies.erase(enemy)
		_touch_stamp.erase(enemy)
	else:
		enemy.restore_look()
	_step_off_feet(enemy if won else null)
	_refresh_gates()


## Frees the witch and Obi from the boxes of the find and the props: the fight stood them where it liked.
## [param gone]: a beaten group, whose body is on its way out.
func _step_off_feet(gone: WorldEnemy) -> void:
	var boxes: Array[Rect2] = _find.world_boxes() if _find != null else ([] as Array[Rect2])
	for found: Node in _layout.find_all(SolidFoot):
		boxes.append((found as SolidFoot).world_box())
	if boxes.is_empty():
		return
	var solids: Array[Rect2] = []
	_obstacle_rects(gone, solids)
	var floors: Array[Rect2] = _floor_rects()
	for who: Node3D in [_witch, _obi]:
		var at := Vector2(who.global_position.x, who.global_position.z)
		var free: Vector2 = FootPush.out(at, FOOT_PUSH_RADIUS, boxes, solids, floors)
		if free != at:
			who.global_position = Vector3(free.x, who.global_position.y, free.y)
		# Obi does not step onto her.
		solids.append(Rect2(free, Vector2.ZERO))


## The loaded room's changing state, for the save: presses left of every gathering spot (by path inside the layout),
## the names of the beaten enemies and, once it is found, that the ingredient in the tall grass is taken.
## Layout content itself is rebuilt from the scene.
func snapshot_state() -> Dictionary:
	var state: Dictionary = _snapshot_spots_and_enemies()
	if room_seed >= 0:
		state["room_seed"] = str(room_seed)
	# Optional, so older saves stay good (no new [constant SaveFile.SAVE_VERSION]): without it nothing was found yet.
	if _hidden_ingredient != null and _hidden_ingredient.taken:
		state["hidden_taken"] = true
	return state


## The seed the loaded room was stitched from (-1: a hand-made room); the host sets it after loading. It is saved with
## the room, so Continue rebuilds exactly this layout (also after a debug rebuild from another seed).
var room_seed: int = -1
## The seed the gathering spots of the next loaded room roll their yields from ([IngredientDrops]); the host sets it
## BEFORE loading (from the run, the node and the room seed), so a resumed room gives exactly the same.
var gather_seed: int = 0
## Substance the room's recipe supply needs ([RecipeSupplySpots]); 0 in a room without one.
var _supply_substance: int = 0


## Substance the loaded room's guards drop at least: what its recipe supply needs (the first room's Plain Bun), else 0.
func get_supply_substance() -> int:
	return _supply_substance


## Gives every spot that rolls by depth its yield for map level [param level], a unit per use (seeded by [member gather_seed] and the
## spot's path in the layout, the name a save knows it by).
func _roll_spots(drops: IngredientDropSettings, level: int) -> void:
	for spot: GatheringSpot in _spots:
		if spot.roll_by_depth:
			var path: String = String(_layout.get_path_to(spot))
			spot.yields = IngredientDrops.roll_spot(drops, level, IngredientDrops.spot_seed(gather_seed, path), spot.uses)


## Lays an ingredient into the tall grass, or none ([HiddenIngredientPlan]), from [member gather_seed]. After the scenery
## is built: that is when the patches are known.
func _hide_ingredient(drops: IngredientDropSettings, level: int) -> void:
	_hidden_ingredient = null
	if _scenery_context == null or get_tall_grass().is_empty():
		return
	var solids: Array[Rect2] = _scenery_context.walls.duplicate()
	if _find != null:
		solids.append_array(_find.world_boxes())
	for found: Node in _layout.find_all(SolidFoot):
		solids.append((found as SolidFoot).world_box())
	var ends: Array[Vector2] = []
	for door: ExitDoor in _doors:
		if door.is_used():
			ends.append(Vector2(door.global_position.x, door.global_position.z))
	var hidden: HiddenIngredientPlan.Hidden = HiddenIngredientPlan.roll(drops, level, IngredientDrops.spot_seed(gather_seed, "tall_grass"),
			get_tall_grass(), _scenery_context.floors, solids, _scenery_context.spawn, ends)
	if hidden == null:
		return
	_hidden_ingredient = HiddenIngredient.new()
	_hidden_ingredient.name = &"HiddenIngredient"
	_hidden_ingredient.ingredient = hidden.ingredient
	_hidden_ingredient.reach = drops.grass_reach
	_layout.add_child(_hidden_ingredient)
	_hidden_ingredient.global_position = Vector3(hidden.at.x, 0.0, hidden.at.y)


func _snapshot_spots_and_enemies() -> Dictionary:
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
	if _hidden_ingredient != null:
		_hidden_ingredient.taken = bool(state.get("hidden_taken", false))
	for enemy_name: Variant in state.get("defeated", []):
		for enemy: WorldEnemy in _enemies.duplicate():
			if enemy.get_enemy_id() == StringName(enemy_name):
				_remove_enemy(enemy)
	if not _enemies.any(func(enemy: WorldEnemy) -> bool: return enemy.role == RoomRules.Role.BOSS):
		# A resumed room with the boss already beaten is light at once.
		_boss_gloom.lift(0.0)
	_refresh_gates()


## Takes [param enemy] out of the room as beaten, without a fight; the caller refreshes the gates.
func _remove_enemy(enemy: WorldEnemy) -> void:
	_rules.defeat(enemy.get_enemy_id())
	_defeated.append(enemy.get_enemy_id())
	_ambushes.erase(enemy)
	_ambush_pops.erase(enemy)
	enemy.vanish()
	_enemies.erase(enemy)
	_touch_stamp.erase(enemy)


## Debug: every enemy leaves as beaten (no fight, no rewards), so the doors and the pentagram open. Returns how many
## groups went; 0 while a fight is on.
func remove_all_enemies() -> int:
	if _rules == null or _rules.is_fight_active():
		return 0
	var gone: Array[WorldEnemy] = _enemies.duplicate()
	for enemy: WorldEnemy in gone:
		if enemy.role == RoomRules.Role.BOSS:
			_boss_gloom.lift()
		_remove_enemy(enemy)
	_refresh_gates()
	return gone.size()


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
			if enemy.role == RoomRules.Role.BOSS:
				_boss_gloom.close_in(0.0)
				_refresh_gates()
				# A resumed witch is at the room's entrance, a long corridor away: too far for any formation or picture.
				teleport_witch(enemy.global_position + Vector3(0, 0, STEP_BACK))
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
## Forgets the props found for fading (props were added or moved at run time); they are found again at the next fight.
func refresh_fade_cache() -> void:
	_prop_units.clear()
	_prop_candidates.clear()
	_prop_of_candidate.clear()
	_fade_cache_ready = false


## True while [param node] (a decoration, an enemy group, a wall or a gate) is faded for the running fight.
func is_faded(node: Node) -> bool:
	return (_fader != null and _fader.is_faded(node)) or (_pillar_sight != null and _pillar_sight.is_faded(node as Node3D))


## Whether the mist walls are up.
func is_backdrop_shown() -> bool:
	return _backdrop != null and _backdrop.is_shown()


## The drawn walls and giant pillars inside the loaded room.
func get_inner_walls() -> InnerWalls:
	return _inner_walls


## The biome of the loaded room (before the first room: the default one).
func get_biome() -> DungeonBiome:
	return _biome


## The patches of tall grass of the loaded room: their middles, extents and blades, the same every time the room is built
## (empty outside the sunken forest).
func get_tall_grass() -> Array[TallGrassPlan.Patch]:
	return _clusters.get_tall_patches()


## What the loaded room's scenery was built from (null without a room or biomes).
func get_scenery_context() -> SceneryContext:
	return _scenery_context


## The fog over the loaded room's walls (nothing in it without [member edge_fog]).
func get_edge_fog() -> EdgeFog:
	return _fog


## The loaded room's drawn floor.
func get_floor_dressing() -> FloorDressing:
	return _floor_dressing


## Changes the floor's drawings and lays them over the loaded room again (a set with nothing drawn brings the
## flagstones back).
func set_floor_tiles(tiles: FloorTileSet) -> void:
	floor_tiles = tiles
	if _layout != null and _floor_dressing != null:
		_dress_floor(_floor_patches())
		_show_laid_patches()
		if _floor_edge != null:
			_floor_edge.lay_lip(_floor_dressing.get_material())


## Obi's freed friend (a story beat's prop) standing at [param at] (world position), in the room: it goes with the
## room and is never saved. The caller awaits its [method FreedFriend.appear] and [method FreedFriend.farewell].
func stage_friend(at: Vector3, instant: bool = false) -> FreedFriend:
	var friend: FreedFriend = FRIEND_SCENE.instantiate() as FreedFriend
	friend.instant = instant
	add_child(friend)
	friend.place_at(at)
	return friend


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


## What lies in the tall grass of the loaded room, also once it is taken (null: nothing).
func get_hidden_ingredient() -> HiddenIngredient:
	return _hidden_ingredient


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


## The small pentagram that takes her home from where she arrived, or null.
func get_way_home() -> Pentagram:
	return _way_home


func get_rules() -> RoomRules:
	return _rules


## As if the witch touched [param enemy]: honours grace and a running fight.
## Returns true when the fight started (encounter_triggered was emitted).
func trigger_encounter(enemy: WorldEnemy) -> bool:
	if enemy == null:
		return false
	var touched: Array[StringName] = [enemy.get_enemy_id()]
	return _start_fight(_rules.pick_encounter(touched))


## One press on [param spot]: returns what it gives (empty once gone). The spot is used at once; [signal gathered]
## grants the bundle at once, or, with [member animate_gathering], when the spot's reaction ends (or at a flush).
func harvest(spot: GatheringSpot) -> Dictionary[StringName, int]:
	if spot == null:
		return {} as Dictionary[StringName, int]
	var animated: bool = animate_gathering and is_inside_tree()
	var bundle: Dictionary[StringName, int] = spot.harvest(animated)
	if bundle.is_empty():
		return bundle
	if not animated:
		gathered.emit(bundle, spot, false)
		return bundle
	var fx: GatherKindFx = _fx_settings().fx_for(spot.get_kind())
	_grants.press(bundle, spot, fx.grant_seconds)
	_play_gather(spot, fx)
	return bundle


## Picks up what lies in the tall grass, as if the witch walked onto it: returns what it gives (empty: nothing there,
## or already taken). Granted like a press ([method harvest]), with a rustle and no move of Obi's.
func take_hidden_ingredient() -> Dictionary[StringName, int]:
	if _hidden_ingredient == null:
		return {} as Dictionary[StringName, int]
	var bundle: Dictionary[StringName, int] = _hidden_ingredient.take()
	if bundle.is_empty():
		return bundle
	if not animate_gathering or not is_inside_tree():
		gathered.emit(bundle, _hidden_ingredient, false)
		return bundle
	var fx: GatherKindFx = _fx_settings().tall_grass
	if fx == null:
		fx = GatherKindFx.new()
	_grants.press(bundle, _hidden_ingredient, fx.grant_seconds)
	var fx_node: GatherFx = _ensure_gather_fx()
	fx_node.burst(_hidden_ingredient.global_position, HiddenIngredient.FLIGHT_HEIGHT, fx)
	fx_node.play(fx.sound, fx.volume_db, fx.pitch, fx.pitch_jitter)
	_clusters.rustle()
	return bundle


## Grants every press still waiting for its reaction, at once (never twice), and stops Obi's gathering move. The world
## calls it when a fight starts, exploring stops and the room is left; the host before a save and when the run ends.
func flush_gathering() -> void:
	_cancel_obi_move()
	for grant: GatherGrants.Grant in _grants.flush():
		_grant(grant, false)


## Presses still waiting to be granted (tests).
func pending_gathers() -> int:
	return _grants.pending_count()


## Screen position (viewport pixels) of the middle of [param source] (a [GatheringSpot] or the [HiddenIngredient]), where
## its ingredient icons start their flight.
func gather_screen_point(source: Node3D) -> Vector2:
	var fallback: Vector2 = get_viewport().get_visible_rect().size * 0.5
	if source == null or not is_instance_valid(source) or not source.is_inside_tree():
		return fallback
	var spot := source as GatheringSpot
	var height: float = spot.get_visual_height() * 0.5 if spot != null else HiddenIngredient.FLIGHT_HEIGHT
	var at: Vector3 = source.global_position + Vector3(0, height, 0)
	return fallback if _camera.is_position_behind(at) else _camera.unproject_position(at)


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


## Uses the pentagram if it is yellow. Returns true when pentagram_used was emitted.
func use_pentagram() -> bool:
	if _pentagram == null or not _pentagram.is_active():
		return false
	pentagram_used.emit()
	return true


## Uses the small pentagram where she arrived. Returns true when way_home_used was emitted: never in a fight or the grace.
func use_way_home() -> bool:
	if _way_home == null or not _exploring or not WayHome.can_use(_rules):
		return false
	way_home_used.emit()
	return true


func teleport_witch(pos: Vector3) -> void:
	_witch.global_position = Vector3(pos.x, 0.0, pos.z)
	_witch.stop()
	_obi.place_near(_witch.global_position)
	_camera.snap()
#endregion


func _start_fight(id: StringName) -> bool:
	if id == &"":
		return false
	var enemy: WorldEnemy = null
	for candidate: WorldEnemy in _enemies:
		if candidate.get_enemy_id() == id:
			enemy = candidate
	if enemy == null:
		return false
	# Nothing gathered waits through a fight (and Obi is back on his trail before the fight line-up takes him).
	flush_gathering()
	_rules.begin_fight(id)
	_witch.stop()
	for each: WorldEnemy in _enemies:
		if is_instance_valid(each):
			each.reset_pose()
	encounter_triggered.emit(enemy)
	return true


#region The boss is summoned
## The boss of a freshly loaded room is not there: no drawing, no body, no fight ([method RoomRules.hide_boss]).
func _hide_boss() -> void:
	for enemy: WorldEnemy in _enemies:
		if enemy.role == RoomRules.Role.BOSS:
			_rules.hide_boss(enemy.get_enemy_id())
			if boss_summon != null:
				enemy.set_floating(boss_summon.float_height, boss_summon.bob_height, boss_summon.bob_seconds)
			enemy.hide_for_ambush()


## True until the boss of the loaded room is summoned (or beaten by the debug menu).
func is_boss_waiting() -> bool:
	return _rules.is_boss_waiting()


## The trap springs: the pentagram turns red, its star goes out, and the boss's fight is on. Returns him, for
## [method play_summon]; null when nobody waits.
func begin_summon() -> WorldEnemy:
	var id: StringName = _rules.summon_boss()
	if id == &"":
		return null
	flush_gathering()
	_witch.stop()
	_refresh_gates()
	for enemy: WorldEnemy in _enemies:
		enemy.reset_pose()
	var found: Array[WorldEnemy] = _enemies.filter(func(enemy: WorldEnemy) -> bool: return enemy.get_enemy_id() == id)
	return found[0]


## The dark circle opens under the pentagram, the witch and Obi hop back to where they will fight
## while the camera takes in the whole scene, [param boss] floats up out
## of the circle to where he floats for the whole fight and the dark closes in round him ([member boss_summon]). Awaitable; it ends when he is up, before the
## shake ([method shake_for_summon]). [param instant]: he is simply there.
func play_summon(boss: WorldEnemy, instant: bool) -> void:
	_stop_summon()
	if instant or boss_summon == null or not is_inside_tree():
		boss.reveal(0.0)
		_boss_gloom.close_in(0.0)
		return
	_obi.following = false
	var tween: Tween = create_tween().set_parallel()
	_summon_tween = tween
	tween.tween_callback(_step_back.bind(boss)).set_delay(boss_summon.step_back_at)
	tween.tween_callback(_summon_circle.open.bind(boss.global_position)).set_delay(boss_summon.circle_at)
	tween.tween_callback(boss.rise.bind(boss_summon.rise_seconds)).set_delay(boss_summon.rise_at)
	tween.tween_callback(_boss_gloom.close_in.bind(boss_summon.dark_seconds)).set_delay(boss_summon.dark_at)
	tween.tween_interval(boss_summon.risen_at())
	await tween.finished


## He screams and the whole view shakes, never the UI. The dark circle closes with it. Awaitable.
func shake_for_summon() -> void:
	if boss_summon == null or not is_inside_tree():
		return
	if boss_summon.scream != null:
		_boss_scream.stream = boss_summon.scream
		_boss_scream.volume_db = boss_summon.scream_volume_db
		_boss_scream.play()
	_fight_rig.kick(boss_summon.shake_size, boss_summon.shake_seconds, boss_summon.shake_cycles)
	_summon_tween = create_tween()
	_summon_tween.tween_interval(boss_summon.shake_seconds)
	await _summon_tween.finished
	_summon_circle.close()


## The witch and Obi go to their places in [param boss]'s fight, facing him; without room for a formation, south of him.
func _step_back(boss: WorldEnemy) -> void:
	var targets: Array[Vector3] = plan_fight(boss).targets()
	if targets.is_empty():
		var at: Vector3 = boss.global_position
		targets = [at + Vector3(0, 0, STEP_BACK), at + Vector3(-1.5, 0, STEP_BACK), at]
	_move_into_line([_witch.get_visual(), _obi.get_visual()], targets, boss_summon.step_back_seconds)
	_face_enemies(targets)
	# She is off to the south, the scene is north of her: the view takes in both, him at his full height, below the HUD.
	var points: Array[Vector3] = _frame_points(_line_actors(boss), targets)
	var away: float = (_witch.global_position - _camera.global_position).dot(-_camera.global_basis.z)
	var pose: Dictionary = _camera.framing_pose(points, _camera.rotation, _camera.fov, away, away + SUMMON_VIEW_BACK, boss_summon.view_rect)
	_camera.glide_to_pose(pose.position, _camera.rotation, _camera.fov, boss_summon.view_seconds)


func _stop_summon() -> void:
	if _summon_tween != null and _summon_tween.is_valid():
		_summon_tween.kill()
	_summon_tween = null
	if _summon_circle != null:
		_summon_circle.vanish()
		_boss_scream.stop()
#endregion


#region Fight line-up
## The witch's, Obi's and [param enemy]'s actors, in slot order (see [FightFormation]).
func _line_actors(enemy: WorldEnemy) -> Array[PlaceholderBillboard]:
	var actors: Array[PlaceholderBillboard] = [_witch.get_visual(), _obi.get_visual()]
	if enemy != null:
		actors.append_array(enemy.get_actors())
	return actors


## Feet and heads of [param actors] once they stand at [param targets].
## [param lift] > 0 also adds a point that high above the head of every enemy behind the front row (z below
## [param back_z]): where its lifted badge hangs.
func _frame_points(actors: Array[PlaceholderBillboard], targets: Array[Vector3], lift: float = 0.0,
		back_z: float = -INF) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for i: int in mini(actors.size(), targets.size()):
		if actors[i] == null:
			continue
		var feet: Vector3 = _feet_at(actors[i], targets[i])
		points.append(feet)
		var head: Vector3 = feet + (actors[i].get_top_global() - actors[i].global_position)
		points.append(head)
		if lift > 0.0 and i >= FightFormation.FIRST_ENEMY_INDEX and targets[i].z < back_z:
			points.append(head + Vector3(0, lift, 0))
	return points


## Where the feet of [param actor] are once it has its place [param target] on the floor: a floating boss keeps his height.
static func _feet_at(actor: PlaceholderBillboard, target: Vector3) -> Vector3:
	return Vector3(target.x, maxf(target.y, actor.global_position.y), target.z)


## The z halfway between the front and the back enemy row of [param targets]; -INF when they share one row.
func _back_row_z(targets: Array[Vector3]) -> float:
	var lo := INF
	var hi := -INF
	for i: int in range(FightFormation.FIRST_ENEMY_INDEX, targets.size()):
		lo = minf(lo, targets[i].z)
		hi = maxf(hi, targets[i].z)
	return (lo + hi) * 0.5 if hi - lo > 0.01 else -INF


## Called by [method FightFormation.plan]: how much the formation must widen so the badges of each band stay
## apart once the camera frames it. Allies' badges hang under their feet; enemies' stand on their heads in a depth
## formation (one band per row), under the feet in the flat row.
func _badge_spread(variant: int, offsets: Array[Vector2], centre: Vector2, actors: Array[PlaceholderBillboard],
		s: FightLayoutSettings) -> float:
	var targets: Array[Vector3] = []
	for o: Vector2 in offsets:
		targets.append(Vector3(centre.x + o.x, 0.0, centre.y + o.y))
	var depth: bool = variant != FightFormation.Variant.ROW
	var lift: float = s.badge_back_row_lift if depth and s.enemy_badges_above else 0.0
	var points: Array[Vector3] = _frame_points(actors, targets, lift, _back_row_z(targets))
	var pose: FightCameraPose = null
	var cam: Vector3 = Vector3.ZERO
	if depth:
		pose = _fight_rig.home_pose(points, variant == FightFormation.Variant.DEPTH_MIRRORED)
	else:
		cam = _camera.framing_position(points)
	var bands: Dictionary = {}
	for i: int in mini(actors.size(), targets.size()):
		if actors[i] == null:
			continue
		var point: Vector3 = _feet_at(actors[i], targets[i])
		var band: int = 0
		if i >= FightFormation.FIRST_ENEMY_INDEX:
			band = 1 + FightFormation.enemy_row(i - FightFormation.FIRST_ENEMY_INDEX) if depth else 1
			# Enemy badges stand on their heads, except in a depth formation that hangs them below the feet.
			if not depth or s.enemy_badges_above:
				point += actors[i].get_top_global() - actors[i].global_position
		var x: float = _fight_rig.screen_point(pose, point).x if depth else _camera.screen_point_from(cam, point).x
		if not bands.has(band):
			bands[band] = [] as Array[float]
		(bands[band] as Array[float]).append(x)
	var gap: float = s.badge_width_px + s.badge_gap_px
	var factor := 1.0
	for band: int in bands:
		factor = maxf(factor, FightFormation.spread_factor(bands[band] as Array[float], gap))
	return factor


## The witch turns to the middle of the enemies standing at their [param targets] (slot order, see [FightFormation]);
## she keeps facing that way after the fight, until she walks.
func _face_enemies(targets: Array[Vector3]) -> void:
	var count: int = targets.size() - FightFormation.FIRST_ENEMY_INDEX
	if count <= 0:
		return
	var middle := Vector3.ZERO
	for i: int in count:
		middle += targets[FightFormation.FIRST_ENEMY_INDEX + i] / count
	var to: Vector3 = middle - targets[FightFormation.WITCH_INDEX]
	_witch.face_vector(Vector2(to.x, to.z))


## The party turns away from the camera (depth fight) or back round: Obi's placeholder is drawn from behind (the
## witch is turned by [method _face_enemies]) and he stops following while turned.
func _turn_party(away: bool) -> void:
	if _witch == null or _obi == null:
		return
	if not away and _party_turned:
		_obi.resume_following()
	_party_turned = away
	_obi.get_visual().facing_away = away


func _any_hopping(actors: Array[PlaceholderBillboard]) -> bool:
	for actor: PlaceholderBillboard in actors:
		if is_instance_valid(actor) and actor.is_hopping():
			return true
	return false


func _stop_hops(enemy: WorldEnemy) -> void:
	for actor: PlaceholderBillboard in _line_actors(enemy):
		if is_instance_valid(actor):
			actor.settle_hop()


## Hops everyone to [param targets] (the witch and Obi as whole bodies, an enemy's actor inside its group), each
## a beat after the last; [param seconds] <= 0 places everyone at once.
func _move_into_line(actors: Array[PlaceholderBillboard], targets: Array[Vector3], seconds: float) -> void:
	var stagger: float = _fight_rig.get_settings().hop_stagger_seconds
	for i: int in mini(actors.size(), targets.size()):
		var mover: Node3D = _witch if i == 0 else (_obi if i == 1 else actors[i])
		actors[i].hop_settings = _fight_rig.get_settings()
		# Who stands there already does not hop on the spot (the summoned boss).
		var there: bool = is_inside_tree() and (mover.global_position - targets[i]).slide(Vector3.UP).length() < 0.05
		actors[i].play_hop_to(targets[i], seconds if is_inside_tree() and not there else 0.0, mover, i * stagger)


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
## The solid ones alone are also added to [param solids]. The boss fights on the pentagram: it is not in his way.
func _obstacle_rects(skip: Node, solids: Array[Rect2]) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if _layout != null:
		_collect_obstacles(_layout, skip, rects, solids)
	return rects


func _collect_obstacles(node: Node, skip: Node, rects: Array[Rect2], solids: Array[Rect2]) -> void:
	# The ring of a round floor only smooths the wall blocks behind it.
	if node == skip or node is RoundWall:
		return
	var fought := skip as WorldEnemy
	if node is Pentagram and fought != null and fought.role == RoomRules.Role.BOSS:
		return
	# The small one is only a drawing on the floor: a fight stands on it.
	if node == _way_home and node != null:
		return
	# A find or a prop is gone for the fight: its boxes must not take a fight's places (without fades it stays, and counts).
	if (node is WalkInFind or node is SolidFoot) and (fight_layout == null or fight_layout.fades_enabled):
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


#region Fades and backdrop
## Puts the fight's look in place: every decoration and bystander group leaves for the whole fight, and, in a depth fight
## ([param home] is the home pose), the walls and gates that stand between a camera and an actor turn see-through.
## [param seconds] <= 0 is immediate.
func _apply_fades(enemy: WorldEnemy, actors: Array[PlaceholderBillboard], targets: Array[Vector3], home: FightCameraPose,
		layout: FightLayoutSettings, seconds: float) -> void:
	if not layout.fades_enabled:
		return
	if home != null:
		_fader.set_camera_position(home.position)
	for other: WorldEnemy in _enemies:
		if other == enemy or not is_instance_valid(other) or not other.visible or other.is_defeated():
			continue
		_fader.fade_to(other, layout.bystander_alpha, seconds)
		_faded_bystanders.append(other)
	for decor: Node in _fight_decor():
		_fader.fade_to(decor, layout.decor_alpha, seconds)
	var boxes: Array[FightOcclusion.ActorBox] = []
	for i: int in mini(actors.size(), targets.size()):
		if is_instance_valid(actors[i]):
			boxes.append(FightOcclusion.ActorBox.make(_feet_at(actors[i], targets[i]), actors[i].get_block_height(), actors[i].block_size.x * 0.5))
	# Pillars turn see-through in every formation; walls and gates only in a depth fight.
	var cameras: Array[Vector3] = _fight_cameras(home, boxes) if home != null else ([] as Array[Vector3])
	_pillar_sight.watch_fight(cameras, boxes,
			Basis.from_euler(home.rotation) if home != null else Basis.IDENTITY)
	if home != null:
		_update_prop_fades(boxes, cameras, layout, seconds)


## What leaves for a fight: the shown things of [constant FightFader.DECOR_GROUP] in this world, each only once (a member
## inside another one goes with it).
func _fight_decor() -> Array[Node]:
	var decor: Array[Node] = []
	for node: Node in get_tree().get_nodes_in_group(FightFader.DECOR_GROUP):
		if not is_ancestor_of(node) or (node is Node3D and not (node as Node3D).is_visible_in_tree()):
			continue
		var above: Node = node.get_parent()
		while above != self and not above.is_in_group(FightFader.DECOR_GROUP):
			above = above.get_parent()
		if above == self:
			decor.append(node)
	return decor


## After a re-frame (spawn or death): the actors and the home shot changed, so the props in the way are
## found again (the decorations stay away). Depth fights only: in the flat row only pillars turn see-through.
func _refresh_fades(stage: WorldCombatStage) -> void:
	if stage == _combat_stage and not stage.depth:
		_pillar_sight.watch_fight([], stage.living_actor_boxes())
	if stage != _combat_stage or not stage.depth or _fight_rig == null or _fight_rig.get_home() == null:
		return
	var layout: FightLayoutSettings = fight_layout if fight_layout != null else FightLayoutSettings.new()
	if not layout.fades_enabled:
		return
	var boxes: Array[FightOcclusion.ActorBox] = stage.living_actor_boxes()
	var seconds: float = layout.fade_out_seconds
	_fader.set_camera_position(_fight_rig.get_home().position)
	var cameras: Array[Vector3] = _fight_cameras(_fight_rig.get_home(), boxes)
	_pillar_sight.watch_fight(cameras, boxes, Basis.from_euler(_fight_rig.get_home().rotation))
	_update_prop_fades(boxes, cameras, layout, seconds)


## The camera positions the occlusion test uses: the home shot, one approximate push-in per enemy (a slot after
## the party's two) and the victory pose. Kicks are ignored.
func _fight_cameras(home: FightCameraPose, boxes: Array[FightOcclusion.ActorBox]) -> Array[Vector3]:
	var settings: FightCameraSettings = _fight_rig.get_settings()
	var cameras: Array[Vector3] = [home.position]
	for i: int in range(FightFormation.FIRST_ENEMY_INDEX, boxes.size()):
		var chest: Vector3 = boxes[i].feet + Vector3.UP * (boxes[i].height * 0.5)
		cameras.append(home.position + (chest - home.position) * settings.push_in_fraction)
	if boxes.size() >= 2:
		var mid: Vector3 = (boxes[0].feet + boxes[1].feet) * 0.5 + Vector3.UP * (boxes[0].height * 0.5)
		cameras.append(home.position + (mid - home.position) * settings.victory_push_fraction)
	return cameras


func _update_prop_fades(boxes: Array[FightOcclusion.ActorBox], cameras: Array[Vector3], layout: FightLayoutSettings,
		seconds: float) -> void:
	_ensure_fade_cache()
	var hits: Array[int] = FightOcclusion.blockers(cameras, boxes, _prop_candidates, layout.occlusion_inflate,
			layout.occlusion_min_samples, layout.occlusion_min_height)
	var now: Array[Node3D] = []
	for index: int in hits:
		var unit: Node3D = _prop_units[_prop_of_candidate[index]]
		# A hidden prop hides nothing.
		if not now.has(unit) and is_instance_valid(unit) and unit.is_visible_in_tree():
			now.append(unit)
	for unit: Node3D in _faded_props.duplicate():
		if not now.has(unit):
			_faded_props.erase(unit)
			_fader.restore(unit, layout.fade_in_seconds)
	for unit: Node3D in now:
		if not _faded_props.has(unit):
			_faded_props.append(unit)
			_fader.fade_to(unit, layout.prop_alpha, seconds)


## The one place that brings the fight's fades back (and hides the mist): called with 0 by every abnormal exit and
## the start of a staging, and with the fade-in time by [method release_camera]. Idempotent.
func _end_fade_staging(seconds: float) -> void:
	if _fader != null:
		_fader.restore_all(seconds)
	_faded_bystanders.clear()
	_faded_props.clear()
	# The pillars go on by what hides the witch now.
	if _pillar_sight != null:
		_pillar_sight.end_fight()
	if _backdrop != null:
		_backdrop.hide_after_fight(seconds)


## What a giant pillar must not hide while the witch explores: her, and near her every enemy group, gathering spot,
## feature and door.
func _sight_targets() -> Array[FightOcclusion.ActorBox]:
	var at: Vector3 = _witch.global_position
	var boxes: Array[FightOcclusion.ActorBox] = [_billboard_box(_witch.get_visual())]
	var near: float = inner_walls.see_through.near_metres
	for enemy: WorldEnemy in _enemies:
		if is_instance_valid(enemy) and enemy.is_visible_in_tree() and SeeThroughRule.is_near(at, enemy.global_position, near):
			for actor: PlaceholderBillboard in enemy.get_actors():
				if is_instance_valid(actor):
					boxes.append(_billboard_box(actor))
	var things: Array[Node3D] = []
	things.append_array(_spots)
	things.append_array(_doors.filter(func(door: ExitDoor) -> bool: return door.is_used()))
	things.append_array([_centrepiece, _pentagram, _way_home, _well])
	for thing: Node3D in things:
		if thing != null and thing.is_visible_in_tree() and SeeThroughRule.is_near(at, thing.global_position, near):
			boxes.append(FightOcclusion.ActorBox.make(thing.global_position, 1.0, 0.5))
	return boxes


static func _billboard_box(actor: PlaceholderBillboard) -> FightOcclusion.ActorBox:
	return FightOcclusion.ActorBox.make(actor.global_position, actor.get_block_height(), actor.block_size.x * 0.5)


## Finds, once per room, the props that may fade when they hide an actor, and their boxes: drawn walls, door gates and
## plain meshes or billboards. Never a decoration (it is gone in a fight), a door's map icon, the pentagram, ground,
## enemies or markers, nor the drawn walls and columns ([PillarSight] fades those).
func _ensure_fade_cache() -> void:
	if _fade_cache_ready or _layout == null:
		return
	_fade_cache_ready = true
	_collect_props(_layout)
	for i: int in _prop_units.size():
		_collect_candidates(_prop_units[i], i)


func _collect_props(node: Node) -> void:
	# Without fades the decorations stay, and stay in the camera's way.
	if node.is_in_group(FightFader.DECOR_GROUP) and (fight_layout == null or fight_layout.fades_enabled):
		return
	var door := node as ExitDoor
	if door != null:
		var gate: Node3D = door.get_gate_view()
		if gate != null:
			_prop_units.append(gate)
		return
	# A wall that is not drawn hides nothing: no fade unit, no camera obstacle.
	var wall := node as WallBlock
	if wall != null and not wall.drawn:
		return
	if node is Pentagram or node is GroundPatch or node is GroundShadow or node is WorldEnemy or node is Camera3D \
			or node is Marker3D and not node is FeatureSpot:
		return
	var as_3d := node as Node3D
	if as_3d != null and (node is WallBlock or node is GatheringSpot or node is Centrepiece or node is SacrificialWell \
			or node is PlaceholderBillboard or node is MeshInstance3D):
		_prop_units.append(as_3d)
		return
	for child: Node in node.get_children(true):
		_collect_props(child)


func _collect_candidates(node: Node, prop: int) -> void:
	# A glow, a shadow or a star hides nothing.
	if node is GlowSprite or node is GroundShadow or node is InteractionStar:
		return
	var geometry := node as GeometryInstance3D
	if geometry != null and geometry.is_inside_tree() and (node is MeshInstance3D or node is SpriteBase3D or node is Label3D):
		var box: AABB = geometry.get_aabb()
		if box.size != Vector3.ZERO:
			_prop_candidates.append(FightOcclusion.Candidate.make(box, geometry.global_transform))
			_prop_of_candidate.append(prop)
	for child: Node in node.get_children(true):
		_collect_candidates(child, prop)


## False when the camera at [param at] would be inside a prop or wall (the victory ease must not end there).
func _camera_clear(at: Vector3) -> bool:
	_ensure_fade_cache()
	for i: int in _prop_candidates.size():
		var candidate: FightOcclusion.Candidate = _prop_candidates[i]
		var unit: Node3D = _prop_units[_prop_of_candidate[i]]
		if is_instance_valid(unit) and not unit.is_visible_in_tree():
			continue
		var local: Vector3 = candidate.xform.affine_inverse() * at
		if candidate.local_aabb.grow(0.3).has_point(local):
			return false
	return not _pillar_sight.is_inside_pillar(at, 0.3)


## The united ground patches (x, z) of the layout; an empty rect when there are none.
func _floor_bounds() -> Rect2:
	var rects: Array[Rect2] = []
	if _layout != null:
		for found: Node in _layout.find_all(GroundPatch):
			var patch := found as GroundPatch
			var half := Vector3(patch.size.x * 0.5, 0.0, patch.size.y * 0.5)
			rects.append(_xz_rect(patch.global_transform * AABB(-half, half * 2.0)))
	if rects.is_empty():
		return Rect2()
	var united: Rect2 = rects[0]
	for r: Rect2 in rects:
		united = united.merge(r)
	return united
#endregion


## Lets every group of the room move a step (idle, wander, chase); frozen in grace, in fights and in overlays.
func _tick_enemies(delta: float) -> void:
	if not enemies_move or _rules.is_fight_active():
		return
	var can_chase: bool = not _rules.is_in_grace()
	for enemy: WorldEnemy in _enemies:
		if is_instance_valid(enemy):
			enemy.tick_patrol(delta, _witch.global_position, can_chase)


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


func _check_find() -> void:
	if _find != null and not _find_told and _find.is_near(_witch.global_position):
		_find_told = true
		find_approached.emit(_find.kind)


func _check_interaction() -> void:
	_way_home_rules.tick(Input.is_action_pressed(&"interact"))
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
			best_dist = d
			best = _well
	if _pentagram != null and _pentagram.is_in_reach(_witch) \
			and _pentagram.global_position.distance_to(_witch.global_position) < best_dist:
		best = _pentagram
	# A gathering spot beside it wins when she stands nearer to that.
	if _way_home != null and _way_home_rules.is_ready(_rules) and _way_home.is_in_reach(_witch) \
			and _way_home.global_position.distance_to(_witch.global_position) < best_dist:
		best = _way_home
	if best == null:
		_prompt.visible = false
		return
	_prompt.visible = true
	_prompt.global_position = best.global_position + Vector3(0, 2.0, 0.3)
	_interaction_verb = _verb_for(best)
	# Touch mode has an on-screen button for the action, so the prompt names no key.
	_prompt.text = _interaction_verb if InputMode.is_touch() else "E: " + _interaction_verb
	if Input.is_action_just_pressed(&"interact"):
		if best is GatheringSpot:
			harvest(best as GatheringSpot)
		elif best is SacrificialWell:
			approach_well()
		elif best == _way_home:
			use_way_home()
		elif best is Pentagram:
			use_pentagram()
		else:
			use_centrepiece()


## The word of the prompt for [param target]: the shopkeeper is somebody to talk to, not a thing to use.
func _verb_for(target: Node3D) -> String:
	if target is GatheringSpot:
		return "gather"
	if target is SacrificialWell:
		return "approach"
	if target is Pentagram:
		return "go home"
	if (target as Centrepiece).kind == MapNodeData.Kind.SHOP:
		return "talk"
	return "use"


#region Warm-up
## Draws one of every effect that otherwise first appears in the middle of play (casts, gathering, dust, mist, the
## scenery's materials, the gather prompt) in front of the camera, with this room's fog, so their shaders are compiled now.
## The room's lamps are off meanwhile: draw this, then each other variant ([method vary_warm_up]). Only
## [FirstUseWarmUp] calls it, under its cover; [method end_warm_up] removes it. Returns the materials to keep.
func warm_up_effects() -> Array[Material]:
	end_warm_up()
	_warm_up_holder = Node3D.new()
	add_child(_warm_up_holder)
	for found: Node in find_children("*", "OmniLight3D", true, false):
		var lamp := found as OmniLight3D
		if lamp.visible:
			lamp.visible = false
			_warm_up_dimmed.append(lamp)
	var at: Vector3 = _camera.global_position - _camera.global_basis.z * WARM_UP_DISTANCE
	_warm_up_holder.global_position = at
	var cast := CastFx3D.new()
	_warm_up_holder.add_child(cast)
	var kept: Array[Material] = cast.warm_up(at)
	kept.append_array(_ensure_gather_fx().warm_up(at))
	var mist: Material = AbyssBackdrop.mist_material(1.0, Color.WHITE)
	var mesh := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.2
	mesh.mesh = quad
	mesh.material_override = mist
	_warm_up_holder.add_child(mesh)
	mesh.global_basis = _camera.global_basis
	kept.append(mist)
	kept.append_array(CaveBackdrop.warm_up(_warm_up_holder, at, _camera.global_basis))
	kept.append_array(SceneryLook.warm_up(_warm_up_holder, at, _camera.global_basis))
	kept.append_array(ParasiteEyes.warm_up(_warm_up_holder, at, _camera.global_basis))
	kept.append_array(GroundShadow.warm_up(_warm_up_holder, at, _camera.global_basis))
	kept.append_array(InnerWalls.warm_up(_warm_up_holder, at, _camera.global_basis))
	kept.append_array(GlowSprite.warm_up(_warm_up_holder, at, _camera.global_basis))
	kept.append_array(InteractionStar.warm_up(_warm_up_holder, at, _camera.global_basis))
	kept.append_array(BiomeAir.warm_up(_warm_up_holder, at, _camera.global_basis))
	kept.append_array(ClusterField.warm_up(_warm_up_holder, at, _camera.global_basis))
	kept.append_array(FloorEdge.warm_up(_warm_up_holder, at, _camera.global_basis))
	kept.append_array(BossGloom.warm_up(_warm_up_holder, at, _camera.global_basis))
	if boss_summon != null:
		kept.append_array(SummonCircle.warm_up(boss_summon, _warm_up_holder, at, _camera.global_basis))
	var dust: FightCameraSettings = fight_camera_settings if fight_camera_settings != null else FightCameraSettings.load_default()
	DustPuff.spawn(_warm_up_holder, at, dust)
	return kept


## Draws what [method warm_up_effects] drew, and the room, another way. The Compatibility renderer compiles another
## shader, unshaded or not, for a thing [param lamp] reaches (a later room's braziers reach all kinds of scenery), and
## for every thing when glow is the other way than the first room has it ([param other_glow], see [method glow_varies]).
func vary_warm_up(lamp: bool, other_glow: bool) -> void:
	if _warm_up_holder == null:
		return
	if _warm_up_lamp == null:
		_warm_up_lamp = OmniLight3D.new()
		_warm_up_lamp.omni_range = 100.0
		_warm_up_lamp.light_energy = 0.01
		_warm_up_holder.add_child(_warm_up_lamp)
	_warm_up_lamp.visible = lamp
	if _environment != null and _environment.environment != null:
		_apply_glow()
		# Where the player's settings never glow, no room will.
		if other_glow and (not InputMode.is_touch() or InputMode.settings.world_glow):
			_environment.environment.glow_enabled = not _environment.environment.glow_enabled


## True when some biomes glow and others do not, so both ways need their shaders.
func glow_varies() -> bool:
	var glowing: int = 0
	var looks: int = 0
	for biome: DungeonBiome in biomes:
		if biome != null and biome.look != null:
			looks += 1
			glowing += int(biome.look.glow_enabled)
	return glowing > 0 and glowing < looks


func end_warm_up() -> void:
	if _warm_up_holder != null:
		_apply_glow()
	_warm_up_lamp = null
	for lamp: OmniLight3D in _warm_up_dimmed:
		if is_instance_valid(lamp):
			lamp.visible = true
	_warm_up_dimmed.clear()
	if _warm_up_holder != null:
		_warm_up_holder.queue_free()
		_warm_up_holder = null
	if _gather_fx != null:
		_gather_fx.stop_all()
#endregion


#region Gathering reactions
func _fx_settings() -> GatherFxSettings:
	return gather_fx_settings if gather_fx_settings != null else GatherFxSettings.load_default()


func _grant(grant: GatherGrants.Grant, animated: bool) -> void:
	var source: Node3D = grant.source as Node3D if is_instance_valid(grant.source) else null
	gathered.emit(grant.bundle, source, animated and source != null and source.is_inside_tree())


func _ensure_gather_fx() -> GatherFx:
	if _gather_fx == null:
		_gather_fx = GatherFx.new(_fx_settings())
		_gather_fx.name = &"GatherFx"
		add_child(_gather_fx)
	return _gather_fx


## Obi's move, the spot's shake (and poof on its last press), particles and sounds of one press on [param spot].
func _play_gather(spot: GatheringSpot, fx: GatherKindFx) -> void:
	var fx_node: GatherFx = _ensure_gather_fx()
	var base: Vector3 = spot.global_position
	var height: float = spot.get_visual_height()
	spot.play_reaction(fx, func() -> void:
		fx_node.burst(base, height, fx)
		fx_node.play(fx.sound, fx.volume_db, fx.pitch, fx.pitch_jitter),
	func() -> void:
		fx_node.poof(base, height))
	_play_obi_move(spot, fx)


func _play_obi_move(spot: GatheringSpot, fx: GatherKindFx) -> void:
	_cancel_obi_move()
	var visual: PlaceholderBillboard = _obi.get_visual()
	if visual == null or not _obi.following:
		return
	_obi_busy = true
	_gather_fx.play(fx.obi_sound, fx.obi_volume_db, 1.0, 0.05)
	_obi_move = create_tween()
	if fx.obi_move == GatherKindFx.ObiMove.HOP_STOMP:
		var from_spot: Vector3 = (_obi.global_position - spot.global_position) * Vector3(1, 0, 1)
		if from_spot.length() < 0.05:
			from_spot = Vector3(-1, 0, 0.5)
		var stomp_at: Vector3 = spot.global_position + from_spot.normalized() * fx.stomp_distance
		_obi.following = false
		visual.play_hop_to(stomp_at, fx.obi_seconds, _obi)
		_obi_move.tween_interval(fx.obi_seconds)
		_obi_move.tween_callback(func() -> void: visual.play_hop(Vector3(0, fx.obi_lift, 0), fx.stomp_seconds))
		_obi_move.tween_interval(fx.stomp_seconds)
		_obi_move.tween_callback(func() -> void:
			var witch_at: Vector3 = _witch.global_position
			var back: Vector3 = (_obi.global_position - witch_at) * Vector3(1, 0, 1)
			if back.length() < 0.05:
				back = Vector3(-1, 0, 0.5)
			visual.play_hop_to(witch_at + back.normalized() * _obi.follow_distance, fx.obi_seconds, _obi))
		_obi_move.tween_interval(fx.obi_seconds)
	else:
		visual.play_hop(Vector3(0, fx.obi_lift, 0), fx.obi_seconds)
		var from: Vector3 = visual.get_top_global(-visual.get_block_height() * 0.3)
		var to: Vector3 = spot.global_position + Vector3(0, spot.get_visual_height() * 0.5, 0.2)
		_gather_fx.bolt(from, to, fx, maxf(fx.impact_seconds, 0.05))
		_obi_move.tween_interval(maxf(fx.obi_seconds, fx.impact_seconds))
	_obi_move.tween_callback(_end_obi_move)


func _end_obi_move() -> void:
	_obi_move = null
	if _obi_busy:
		_obi_busy = false
		_obi.resume_following()


## Stops Obi's gathering move where it is and gives him back to following (idempotent; nothing when he has none).
func _cancel_obi_move() -> void:
	if _obi_move != null and _obi_move.is_valid():
		_obi_move.kill()
	_obi_move = null
	if not _obi_busy:
		return
	_obi_busy = false
	var visual: PlaceholderBillboard = _obi.get_visual()
	if visual != null:
		visual.restore()
	_obi.resume_following()
#endregion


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


## Lays the small pentagram that takes her home where she arrives. The layout is in the tree.
func _place_way_home() -> void:
	_way_home = WAY_HOME_SCENE.instantiate() as Pentagram
	_layout.add_child(_way_home)
	_way_home.global_position = _layout.get_spawn_position() * Vector3(1, 0, 1)
	_way_home.set_active(true)


## Replaces the gathering spot the layout's [member RoomLayout.well_spot] names with a sacrificial well (same place), whose
## id is the node's id.
func _place_well(node: MapNodeData) -> void:
	_well = null
	if node == null or well_scene == null:
		return
	var path: NodePath = _layout.well_spot
	if path.is_empty():
		return
	var spot: Node3D = _layout.get_node_or_null(path) as Node3D
	if spot == null:
		push_error("RoomWorld: node '%s' has no well spot '%s' in its room" % [node.id, path])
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


#region Abyss look
## Makes the biome of [param node] (null: the default one) the room's, and gives the world its look. Before the layout
## enters the tree.
func _use_biome(node: MapNodeData) -> void:
	_level = node.level if node != null else 1
	_biome = DungeonBiomes.for_node(biomes, node)
	if _biome == null:
		return
	abyss_look = _biome.look
	edge_fog = _biome.edge_fog
	floor_tiles = _biome.floor_tiles
	inner_walls = _biome.inner_walls
	_apply_look_to_world()


func _apply_glow(_touch: bool = false) -> void:
	if abyss_look != null and _environment != null and _environment.environment != null:
		_environment.environment.glow_enabled = abyss_look.glow_enabled \
				and (not InputMode.is_touch() or InputMode.settings.world_glow)


## The world-wide part of [member abyss_look]: background, ambient light, fog, glow, the moonlight and the vignette.
## Called for every room; the light levels are the look's own again until [method _apply_light] scales them.
func _apply_look_to_world() -> void:
	if abyss_look == null:
		return
	var look: AbyssLook = abyss_look
	if _environment != null and _environment.environment != null:
		var env: Environment = _environment.environment
		env.background_mode = Environment.BG_COLOR
		env.background_color = look.void_color
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = look.ambient_color
		_ambient_energy = look.ambient_energy
		env.ambient_light_energy = _ambient_energy
		env.fog_enabled = look.fog_enabled
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_light_color = look.void_color
		env.fog_density = look.fog_density
		env.fog_depth_begin = look.fog_begin
		env.fog_depth_end = maxf(look.fog_end, look.fog_begin + 1.0)
		env.fog_sky_affect = 0.0
		_apply_glow()
		env.glow_intensity = look.glow_intensity
		env.glow_bloom = look.glow_bloom
	if _sun != null:
		_sun.light_color = look.moon_color
		_sun_energy = look.moon_energy
		_sun.light_energy = _sun_energy
	_apply_vignette(look)


## One layer for all rooms, made by the first look that has a vignette.
func _apply_vignette(look: AbyssLook) -> void:
	if _vignette == null:
		if look.vignette_strength <= 0.0:
			return
		_vignette = CanvasLayer.new()
		_vignette.name = "Vignette"
		# Over the 3D world, under every UI on the default layer.
		_vignette.layer = -1
		var rect := ColorRect.new()
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_vignette_material = ShaderMaterial.new()
		_vignette_material.shader = VIGNETTE_SHADER
		rect.material = _vignette_material
		_vignette.add_child(rect)
		add_child(_vignette)
	_vignette.visible = look.vignette_strength > 0.0
	_vignette_material.set_shader_parameter(&"tint", look.vignette_color)
	_vignette_material.set_shader_parameter(&"strength", look.vignette_strength)


## The per-room part: stone floors, the cave round the floor, the cap on prop lights, the fight mist
## in the void's colour.
func _apply_look_to_room() -> void:
	if abyss_look == null or _layout == null:
		_cave.clear()
		return
	var look: AbyssLook = abyss_look
	var floor_rects: Array[Rect2] = []
	for found: Node in _layout.find_all(GroundPatch):
		var patch := found as GroundPatch
		# Patches laid over the floor (cracks, rugs) keep their own tint; the floor itself takes the look's.
		var on_floor: bool = patch.global_position.y < 0.005
		if look.restyle_rooms and not patch.planks:
			if on_floor:
				patch.tint = look.floor_tint
			patch.moss_color = look.moss_color
			patch.moss_amount = look.moss_amount if on_floor else 0.0
			patch.slab_metres = look.slab_metres
			patch.stone = true
		if on_floor:
			var half := Vector3(patch.size.x * 0.5, 0.0, patch.size.y * 0.5)
			floor_rects.append(_xz_rect(patch.global_transform * AABB(-half, half * 2.0)))
	var lights: int = 0
	for found: Node in _layout.find_children("*", "OmniLight3D", true, false):
		var light := found as OmniLight3D
		if light.is_in_group(RoomAssembler.PROP_LIGHT_GROUP):
			light.visible = lights < look.max_prop_lights
			lights += 1
	_backdrop.set_color(look.void_color)
	var under: Array[Rect2] = []
	var rows: Array[Rect2] = []
	for round_floor: RoundFloor in _read_rounds(rows):
		under.append_array(round_floor.inner_strips())
	for rect: Rect2 in floor_rects:
		if not rows.has(rect):
			under.append(rect)
	_cave.build(look, under, _rects_seed(floor_rects))


## The round floors of the layout; the rects of their rows are added to [param rows].
func _read_rounds(rows: Array[Rect2]) -> Array[RoundFloor]:
	var found: Array[RoundFloor] = []
	for node: Node in _layout.find_all(RoundArena):
		var arena := node as RoundArena
		found.append(arena.get_shape())
		for patch: GroundPatch in arena.get_patches():
			rows.append(_patch_rect(patch))
	return found


## A seed from the floor's shape, so a room's cave and floor are the same every time it is built.
static func _rects_seed(rects: Array[Rect2]) -> int:
	var h: int = 17
	for r: Rect2 in rects:
		h = hash([h, roundi(r.position.x * 10.0), roundi(r.position.y * 10.0), roundi(r.size.x * 10.0), roundi(r.size.y * 10.0)])
	return h


func get_cave() -> CaveBackdrop:
	return _cave
#endregion


#region Scenery
## The flat drawings of the loaded room, once its doors know where they lead: the drawn floor, and the fog in place of
## the walls. Looks only: the walls still stop the witch. Seeded from the floor's shape, not [member room_seed], which
## the host sets after loading.
func _build_scenery() -> void:
	var patches: Array[GroundPatch] = _floor_patches()
	var floors: Array[Rect2] = []
	for patch: GroundPatch in patches:
		floors.append(_patch_rect(patch))
	_scenery_seed = _rects_seed(floors)
	var walls: Array[Rect2] = []
	var blocks: Array[WallBlock] = []
	for found: Node in _layout.find_all(WallBlock):
		var wall := found as WallBlock
		if wall.planks:
			continue
		blocks.append(wall)
		var box := AABB(Vector3(-wall.size.x * 0.5, 0.0, -wall.size.z * 0.5), wall.size)
		walls.append(_xz_rect(wall.global_transform * box))
	_scenery_context = _make_scenery_context(floors, walls.duplicate())
	# The look has given the patches their whole rects back.
	for found: Node in _layout.find_all(RoundArena):
		(found as RoundArena).cut_ground()
	_dress_floor(patches)
	_show_laid_patches()
	if edge_fog != null:
		_build_walls_and_fog(blocks, walls, floors)
	_dim_scenery()
	if _scenery_context != null:
		SceneryLook.dress(_layout, _scenery_context)
		if _find != null:
			_find.dress(_scenery_context)
	_add_ground_shadows()
	if _scenery_context == null:
		return
	_air.build(_scenery_context)
	_clusters.build(_scenery_context)
	_floor_edge.build(_scenery_context)
	_floor_edge.lay_lip(_floor_dressing.get_material())
	_boss_gloom.build(_scenery_context)
	_cover_in_gloom()


## Hands the boss room's dark what it lies on ([method BossGloom.cover]).
func _cover_in_gloom() -> void:
	var floors: Array[Node] = [_floor_edge.get_lip()]
	for door: ExitDoor in _doors:
		floors.append(door.get_gate_view())
	_boss_gloom.cover(_floor_dressing.get_material(), floors, [_inner_walls, _floor_edge.get_hanging()], [_cave, _fog], _backdrop,
			_environment.environment if _environment != null else null,
			abyss_look.void_color if abyss_look != null else AbyssLook.new().void_color)


func _read_way_to_boss() -> void:
	var places: Array[Node] = _layout.find_all(BossPlaces)
	_approach = (places[0] as BossPlaces).get_approach() if not places.is_empty() else null
	var pulls: Array[Node] = _layout.find_all(CameraPullBack)
	_pull_back = pulls[0] as CameraPullBack if not pulls.is_empty() else null


func _camera_extra(feet: Vector3) -> float:
	return _pull_back.get_extra(feet, InputMode.is_touch()) if _pull_back != null else 0.0


## The way to the boss of the loaded room (null: it has none), and how far along its corridor the witch is, 0 to 1.
func get_boss_approach() -> BossApproach:
	return _approach


func get_boss_progress() -> float:
	return _approach.progress(Vector2(_witch.global_position.x, _witch.global_position.z)) if _approach != null else 0.0


## True once the loaded room's boss is beaten (its pentagram is open); false in a room without one.
func is_boss_beaten() -> bool:
	return _pentagram != null and _rules != null and _rules.is_pentagram_open()


func get_air() -> BiomeAir:
	return _air


func get_boss_gloom() -> BossGloom:
	return _boss_gloom


## The drawn floor under [param patches], at the room's brightness and with its share of the parasite.
func _dress_floor(patches: Array[GroundPatch]) -> void:
	var context: SceneryContext = _scenery_context
	_floor_dressing.apply(patches, floor_tiles, _scenery_seed,
			context.floor_brightness() if context != null else 1.0,
			context.floor_infection_at if context != null else Callable(), context.floor_share if context != null else Callable())


## Gates and walls are unlit drawings: the biome and the room dim them ([method SceneryContext.wall_brightness]).
func _dim_scenery() -> void:
	if _scenery_context == null:
		return
	var value: float = _scenery_context.wall_brightness()
	for door: ExitDoor in _doors:
		if door.get_gate_view() != null:
			SceneryLook.set_brightness(door.get_gate_view(), value)
	SceneryLook.set_brightness(_inner_walls, value)


## A shadow under everything that stands in the room. The enemies, the witch and Obi bring their own.
func _add_ground_shadows() -> void:
	var standing: Array[Node] = []
	standing.append_array(_spots)
	if _find != null:
		standing.append_array(_find.get_pieces().filter(func(piece: FindPiece) -> bool: return piece.casts_shadow))
	# A centrepiece puts shadows under its own parts.
	standing.append(_well)
	standing.append_array(_layout.find_all(PlaceholderBillboard).filter(func(node: Node) -> bool:
			return node.is_in_group(FightFader.DECOR_GROUP)))
	for thing: Node in standing:
		var node := thing as Node3D
		# A shadow lies on the floor: not under a thing that hangs or sits high up.
		if node != null and node.global_position.y < 0.3:
			var billboard := node as PlaceholderBillboard
			if billboard != null:
				var art := billboard.get_meta(SceneryLook.ART_META, null) as SceneryArt
				GroundShadow.attach(node, 0.0, art.shadow_back_metres() if art != null else 0.0)
			else:
				GroundShadow.attach(node, float(node.call(&"get_shadow_width")), float(node.call(&"get_shadow_back")))


## Null without a biome.
func _make_scenery_context(floors: Array[Rect2], walls: Array[Rect2]) -> SceneryContext:
	if _biome == null:
		return null
	var context := SceneryContext.new()
	context.biome = _biome
	context.level = _level
	context.infection = infection
	context.seed_value = _scenery_seed
	context.floors = floors
	context.rounds = _read_rounds(context.round_rows)
	context.approach = _approach
	context.walls = walls
	context.doors = _doors.duplicate()
	context.spots = _spots.duplicate()
	context.enemies = _enemies.duplicate()
	context.well = _well
	context.centrepiece = _centrepiece
	context.pentagram = _pentagram
	if _pentagram != null:
		context.pentagram_at = Vector2(_pentagram.global_position.x, _pentagram.global_position.z)
	if _way_home != null:
		context.way_home_at = Vector2(_way_home.global_position.x, _way_home.global_position.z)
	context.layout = _layout
	context.witch = _witch
	context.camera = _camera
	var spawn: Vector3 = _layout.get_spawn_position()
	context.spawn = Vector2(spawn.x, spawn.z)
	for enemy: WorldEnemy in _enemies:
		if enemy.role == RoomRules.Role.BOSS:
			context.has_boss = true
			context.boss_at = Vector2(enemy.global_position.x, enemy.global_position.z)
	return context


## The edge walls' fog and the drawings of the inner walls. [param walls] are the rects of [param blocks].
func _build_walls_and_fog(blocks: Array[WallBlock], walls: Array[Rect2], floors: Array[Rect2]) -> void:
	# A gate keeps its opening free of fog; a door with nothing to show is fogged over like the wall round it.
	for door: ExitDoor in _doors:
		if not door.has_gate():
			walls.append(door.plug_rect())
	var void_color: Color = abyss_look.void_color if abyss_look != null else AbyssLook.new().void_color
	var inner_at: PackedInt32Array = EdgeFogPlan.inner_walls(walls, floors)
	# Edge walls vanish under the fog; over the inner ones (floor all round), and where an edge wall runs on into the room,
	# stand their drawings.
	var inner: Array[Rect2] = []
	# The blocks of a round floor stand for its curve: they are never drawn, its far row follows the circle.
	var of_round: Dictionary[WallBlock, bool] = {}
	for found: Node in _layout.find_all(RoundArena):
		for block: WallBlock in (found as RoundArena).get_blocks():
			of_round[block] = true
	for i: int in blocks.size():
		if of_round.has(blocks[i]):
			blocks[i].drawn = false
			continue
		var is_inner: bool = inner_at.has(i)
		blocks[i].drawn = is_inner and inner_walls == null
		if is_inner:
			inner.append(walls[i])
		else:
			inner.append_array(EdgeFogPlan.parts_on_floor(walls[i], floors))
	if _scenery_context != null:
		_scenery_context.inner_walls = inner
	if inner_walls != null:
		var straight: Array[Rect2] = walls.duplicate()
		for i: int in range(blocks.size() - 1, -1, -1):
			if of_round.has(blocks[i]):
				straight.remove_at(i)
		var far: Array[Rect2] = InnerWallPlan.far_walls(straight, EdgeFogPlan.inner_walls(straight, floors), floors)
		var tall_round: Array[Vector2] = []
		if _centrepiece != null and _centrepiece.kind == MapNodeData.Kind.SHOP:
			tall_round.append(Vector2(_centrepiece.global_position.x, _centrepiece.global_position.z))
		_inner_walls.build(inner, inner_walls, _scenery_seed, far, _scenery_context, tall_round)
		for i: int in blocks.size():
			if inner_at.has(i) and minf(walls[i].size.x, walls[i].size.y) >= inner_walls.pillar_min_side - 0.001:
				InnerWalls.round_off(blocks[i])
		_pillar_sight.watch(_inner_walls, inner_walls.see_through, _spots, _fader.is_faded)
	var gates: Array[Rect2] = []
	for door: ExitDoor in _doors:
		if door.has_gate():
			gates.append(door.plug_rect())
	var sides: Array[FloorEdgePlan.Edge] = [FloorEdgePlan.Edge.FAR]
	if edge_fog.has_side_fog():
		sides.append_array([FloorEdgePlan.Edge.LEFT, FloorEdgePlan.Edge.RIGHT])
	var rows: Array[Rect2] = []
	var rounds: Array[RoundFloor] = _read_rounds(rows)
	_fog.build(FloorEdgePlan.without_rows(FloorEdgePlan.runs(floors, gates, sides), rows),
			floors.filter(func(rect: Rect2) -> bool: return not rows.has(rect)), gates, edge_fog, void_color, rounds)


## The flagstone patches laid over the floor (cracks) belong to the flagstone look: hidden while drawn tiles are the
## floor, which bring their own overlays.
func _show_laid_patches() -> void:
	if _layout == null:
		return
	for found: Node in _layout.find_all(GroundPatch):
		var patch := found as GroundPatch
		if not patch.planks and patch.global_position.y >= 0.005:
			patch.visible = not _floor_dressing.has_base()


## The patches that are the floor itself: at ground level (not a rug or cracks laid over it) and not floorboards.
func _floor_patches() -> Array[GroundPatch]:
	var patches: Array[GroundPatch] = []
	if _layout != null:
		for found: Node in _layout.find_all(GroundPatch):
			var patch := found as GroundPatch
			if not patch.planks and patch.global_position.y < 0.005:
				patches.append(patch)
	return patches


static func _patch_rect(patch: GroundPatch) -> Rect2:
	var half := Vector3(patch.size.x * 0.5, 0.0, patch.size.y * 0.5)
	return _xz_rect(patch.global_transform * AABB(-half, half * 2.0))
#endregion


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
		# A boss nobody has summoned yet leaves it looking like the way home.
		_pentagram.set_active(_rules.is_pentagram_open() or _rules.is_boss_waiting())


func _clear_layout() -> void:
	flush_gathering()
	_stop_summon()
	if _gather_fx != null:
		_gather_fx.stop_all()
	if _fader != null:
		_fader.forget()
	_faded_bystanders.clear()
	_faded_props.clear()
	_prop_units.clear()
	_prop_candidates.clear()
	_prop_of_candidate.clear()
	_fade_cache_ready = false
	if _backdrop != null:
		_backdrop.hide_after_fight(0.0)
	if _fog != null:
		_fog.clear()
	if _floor_dressing != null:
		_floor_dressing.clear()
	if _pillar_sight != null:
		_pillar_sight.clear()
		_inner_walls.clear()
	if _air != null:
		_air.clear()
		_clusters.clear()
		_floor_edge.clear()
		_boss_gloom.clear()
	_scenery_context = null
	if _layout != null:
		_layout_slot.remove_child(_layout)
		_layout.queue_free()
	_layout = null
	_enemies.clear()
	_ambushes.clear()
	_ambush_pops.clear()
	_spots.clear()
	_hidden_ingredient = null
	_doors.clear()
	_centrepiece = null
	_pentagram = null
	_way_home = null
	_well = null
	_find = null
	_approach = null
	_pull_back = null


func _load_preview_if_empty() -> void:
	if _layout != null or preview_layout == null:
		return
	var next: Array[MapNodeData] = []
	for kind: MapNodeData.Kind in [MapNodeData.Kind.CAULDRON, MapNodeData.Kind.CAMPFIRE]:
		var n := MapNodeData.new()
		n.kind = kind
		n.id = StringName("preview_%d" % next.size())
		next.append(n)
	load_room(preview_layout, null, next, default_settings)
	set_exploring(true)
