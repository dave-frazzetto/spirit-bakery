extends Node
## Screenshot probe for animated enemy art (tools/web_shots, runs invisibly in a web build): the Strange Creature
## beside the witch in the abyss edge room, a depth fight against two of them in the first stitched room with its
## attack, hit and death caught in slow motion, and the 2D Combat Test fight against them.
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/combat/enemy_frames_probe.gd <png prefix> 1920x1080

const ENEMY := "strange_creature"
## Game speed while an animation is caught, and the game seconds between two of its shots.
const SLOW := 0.1
const STEP := 0.085

var host: Node


func _prepare() -> void:
	GameState.start_new_game()
	GameState.set_flag(&"intro_seen")
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		if beat != null and beat.once == StoryBeat.OnceScope.SAVE and beat.once_per == &"":
			GameState.set_flag(beat.get_once_flag())


func _wait_exploring() -> DungeonRun:
	var run_node: DungeonRun = null
	for i: int in 600:
		await get_tree().process_frame
		run_node = SceneRouter.current_scene_node as DungeonRun
		if run_node != null and run_node.get_world() != null and run_node.get_state() == DungeonRun.State.EXPLORING:
			break
	return run_node


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


## [param count] shots of the animation just started on [param actor], in slow motion.
func _burst(shot_name: String, actor: PlaceholderBillboard, count: int) -> void:
	var sprite := actor.find_children("*", "AnimatedSprite3D", true, false)[0] as AnimatedSprite3D
	for i: int in count:
		print("%s_%d: %s frame %d" % [shot_name, i, sprite.animation, sprite.frame])
		await host.shot("%s_%d" % [shot_name, i])
		await _seconds(STEP)


func run() -> void:
	_prepare()
	SceneRouter.goto(&"dungeon")
	var edge: DungeonRun = await _wait_exploring()
	var world: RoomWorld = edge.get_world()
	world.enemies_move = false
	var guard: WorldEnemy = world.get_enemies()[0]
	world.teleport_witch(guard.global_position * Vector3(1, 0, 1) + Vector3(1.6, 0, 1.2))
	world.get_camera().snap()
	await _seconds(1.0)
	await host.shot("a_edge_room")

	_prepare()
	SceneRouter.goto(&"dungeon", {SceneRouter.KEY_SKIP_TO_GENERATED: true})
	await _seconds(0.3)
	var run_node: DungeonRun = await _wait_exploring()
	world = run_node.get_world()
	run_node.instant = false
	var encounter := EncounterData.new()
	var foes: Array[EnemyData] = []
	for i: int in 2:
		foes.append(load("res://data/enemies/%s.tres" % ENEMY) as EnemyData)
	encounter.enemies = foes
	var picked: WorldEnemy = null
	for enemy: WorldEnemy in world.get_enemies():
		enemy.encounter = encounter
		if world.plan_fight(enemy).is_depth():
			picked = enemy
			break
	if picked == null:
		picked = world.get_enemies()[0]
	world.get_rules().tick(100.0)
	world.trigger_encounter(picked)
	var scene: CombatScene = null
	for i: int in 900:
		await get_tree().process_frame
		scene = run_node.get_combat_overlay() as CombatScene
		if scene != null and not scene.is_animating() and scene.modulate.a > 0.99:
			break
	await _seconds(2.0)
	await host.shot("b_fight_idle")
	var stage: CombatStage = scene._stage
	var engine: CombatEngine = scene.get_engine()
	var first: int = scene.get_stage_slot(engine.enemies[0])
	var second: int = scene.get_stage_slot(engine.enemies[1])
	var one: PlaceholderBillboard = picked.get_actors()[0]
	var two: PlaceholderBillboard = picked.get_actors()[1]
	print("drawn height %.4f m, block %s, art scale %.4f, feet y %.3f" % [one.get_block_height(), one.block_size,
			one.art_scale, one.global_position.y])
	Engine.time_scale = SLOW
	stage.play_lunge(first, CombatStage.WITCH, 0.5)
	await _burst("c_attack", one, 5)
	await _seconds(0.5)
	stage.play_hit(second, 0.3)
	await _burst("d_hit", two, 3)
	await _seconds(0.5)
	stage.play_death(first, 0.8)
	await _burst("e_death", one, 9)
	Engine.time_scale = 1.0

	_prepare()
	var request := CombatRequest.new()
	request.encounter = encounter
	request.deck = GameState.deck.duplicate()
	request.max_health = 40
	request.health = 40
	request.rng_seed = 1
	SceneRouter.goto(&"combat", {SceneRouter.KEY_COMBAT_REQUEST: request, SceneRouter.KEY_RETURN_SCENE: &"combat_test"})
	await _seconds(3.5)
	await host.shot("f_combat_test")
