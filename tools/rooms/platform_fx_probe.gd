extends Node
## Screenshot probe for the platform's effects (tools/web_shots, runs invisibly in a web build): Obi's casts in a real
## depth fight ([CastFx3D]: the ward, and the glow, flames and fireworks of every tier), and one press of every kind of
## gathering spot ([GatherFx]: bolt, leaves or chips, poof). Time runs slowly, so every moment can be caught.
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/rooms/platform_fx_probe.gd <png prefix> 1920x1080 [?part=casts]
## Two runs, because one is stopped after 100 s: the gathering, then with `?part=casts` the casts.

## The same rooms every time, to compare two builds.
const MAP_SEED := 7
const SLOW := 0.15
const CAST_SECONDS := 0.3
## Seconds after the cast (or the press) of each shot.
const CAST_SHOTS: Array[float] = [0.09, 0.2, 0.36]
const GATHER_SHOTS: Dictionary = {
	GatherFxSettings.Kind.BUSH: [0.1, 0.19, 0.32, 0.72, 0.9],
	GatherFxSettings.Kind.TREE: [0.12, 0.24, 0.6, 0.8, 0.95],
	GatherFxSettings.Kind.BARREL: [0.3, 0.5, 0.75, 0.9],
}

var host: Node


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _kinds(world: RoomWorld) -> Dictionary:
	var found: Dictionary = {}
	for spot: GatheringSpot in world.get_gathering_spots():
		if not found.has(spot.get_kind()) and not spot.is_depleted():
			found[spot.get_kind()] = spot
	return found


## Shots at [param moments] (game seconds from now) in slow motion.
func _shots(moments: Array, prefix: String) -> void:
	Engine.time_scale = SLOW
	var elapsed: float = 0.0
	for i: int in moments.size():
		await _seconds(float(moments[i]) - elapsed)
		elapsed = float(moments[i])
		await host.shot("%s_%d" % [prefix, i])
	Engine.time_scale = 1.0


func run() -> void:
	GameState.start_new_game()
	GameState.set_flag(&"intro_seen")
	GameState.set_flag(MoonlightOnboarding.FLAG)
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		if beat != null and beat.once == StoryBeat.OnceScope.SAVE and beat.once_per == &"":
			GameState.set_flag(beat.get_once_flag())
	# No "New ingredient discovered" in the middle.
	for file: String in ResourceLoader.list_directory("res://data/ingredients"):
		GameState.discovered_ingredients.append((load("res://data/ingredients/" + file) as IngredientData).id)
	SceneRouter.goto(&"dungeon", {SceneRouter.KEY_SKIP_TO_GENERATED: true, DungeonRun.KEY_MAP_SEED: MAP_SEED})
	var run_node: DungeonRun = null
	for i: int in 600:
		await get_tree().process_frame
		run_node = SceneRouter.current_scene_node as DungeonRun
		if run_node != null and run_node.get_world() != null and run_node.get_state() == DungeonRun.State.EXPLORING:
			break
	var world: RoomWorld = run_node.get_world()
	if str(JavaScriptBridge.eval("location.search", true)).contains("part=casts"):
		await _casts(run_node, world)
	else:
		await _gathers(run_node, world)


func _gathers(run_node: DungeonRun, world: RoomWorld) -> void:
	var spots: Dictionary = _kinds(world)
	var seed_value: int = 1
	while spots.size() < 3 and seed_value < 200:
		if run_node.rebuild_room(seed_value):
			await get_tree().process_frame
			spots = _kinds(world)
		seed_value += 1
	world.enemies_move = false
	world.get_rules().tick(-100.0)
	for kind: int in GATHER_SHOTS:
		if not spots.has(kind):
			print("platform fx probe: no spot of kind ", kind)
			continue
		var spot: GatheringSpot = spots[kind]
		spot.set_presses_left(1)
		world.teleport_witch(spot.global_position + Vector3(1.4, 0, 0.5))
		await _seconds(0.9)
		if run_node.get_state() != DungeonRun.State.EXPLORING:
			print("platform fx probe: not exploring at kind ", kind)
			continue
		world.harvest(spot)
		await _shots(GATHER_SHOTS[kind], "gather_%d" % kind)
		await _seconds(1.5)


func _casts(run_node: DungeonRun, world: RoomWorld) -> void:
	run_node.instant = false
	var picked: WorldEnemy = null
	for enemy: WorldEnemy in world.get_enemies():
		if world.plan_fight(enemy).is_depth():
			picked = enemy
			break
	if picked == null:
		picked = world.get_enemies()[0]
	world.get_rules().tick(200.0)
	world.trigger_encounter(picked)
	var scene: CombatScene = null
	for i: int in 900:
		await get_tree().process_frame
		scene = run_node.get_combat_overlay() as CombatScene
		if scene != null and not scene.is_animating() and scene.modulate.a > 0.99:
			break
	await _seconds(1.5)
	var stage: CombatStage = scene.get(&"_stage") as CombatStage
	var target: Array[int] = [0]
	for tier: int in 4:
		# The ward grows with the tier, the rest of a cast does not depend on the kind.
		for kind: int in [CardData.Kind.DEFENSE] if tier % 3 == 0 else [CardData.Kind.ATTACK]:
			stage.play_cast(kind, target, tier, CAST_SECONDS)
			await _shots(CAST_SHOTS, "cast_t%d_k%d" % [tier, kind])
			await _seconds(1.2)
