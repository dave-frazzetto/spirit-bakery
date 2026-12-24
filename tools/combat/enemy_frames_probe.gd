extends Node
## Screenshot probe for animated enemy art (tools/web_shots, runs invisibly in a web build): the Strange Creature in
## the abyss edge room, then a fight against two of them in the first stitched room, caught in its idle, mid-attack,
## mid-hit and mid-melt.
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/combat/enemy_frames_probe.gd <png prefix> 1920x1080

const ENEMY := "strange_creature"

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


func run() -> void:
	_prepare()
	SceneRouter.goto(&"dungeon")
	var edge: DungeonRun = await _wait_exploring()
	var world: RoomWorld = edge.get_world()
	world.enemies_move = false
	var guard: WorldEnemy = world.get_enemies()[0] if not world.get_enemies().is_empty() else null
	if guard != null:
		world.teleport_witch(guard.global_position + Vector3(0, 0, 4.5))
	await _seconds(1.5)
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
	await _seconds(1.5)
	await host.shot("b_fight_idle")
	var stage: CombatStage = scene._stage
	var engine: CombatEngine = scene.get_engine()
	var first: int = scene.get_stage_slot(engine.enemies[0])
	var second: int = scene.get_stage_slot(engine.enemies[1])
	stage.play_lunge(first, CombatStage.WITCH, 0.3)
	await _seconds(0.28)
	await host.shot("c_attack")
	await _seconds(1.0)
	stage.play_hit(second, 0.3)
	await _seconds(0.06)
	await host.shot("d_hit")
	await _seconds(1.0)
	stage.play_death(first, 0.4)
	await _seconds(0.5)
	await host.shot("e_melting")
	await _seconds(0.6)
	await host.shot("f_melted")
