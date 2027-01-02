extends Node
## Sweep probe (docs/balance/sweep.md): a dungeon fight in the first stitched room, staged in depth. FOES picks the
## encounter; with SPLIT the front enemy (a Tentacle Spider) is dropped to 1 HP and hit, so it splits mid-turn and the camera
## re-frames; then a second enemy is killed so the camera re-frames on a death too.
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/web_shots/sweep/fight_probe.gd <png prefix> 1920x1080 [?touch=1]
## Copy the file and change FOES / SPLIT / NAME for another fight (fight4_probe.gd is the four-enemy copy).

const FOES: Array = ["giant_toad", "fluffy_armadillo", "giant_bat", "floating_eye"]
const SPLIT := false
const NAME := "fight4"

var host: Node


func _encounter() -> EncounterData:
	var encounter := EncounterData.new()
	var foes: Array[EnemyData] = []
	for id: String in FOES:
		foes.append(load("res://data/enemies/%s.tres" % id) as EnemyData)
	encounter.enemies = foes
	return encounter


func _attack_index(engine: CombatEngine) -> int:
	for i: int in engine.hand.size():
		if engine.hand[i].cast_kind() == CardData.Kind.ATTACK:
			return i
	return 0


func run() -> void:
	GameState.start_new_game()
	GameState.set_flag(&"intro_seen")
	GameState.set_flag(MoonlightOnboarding.FLAG)
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		if beat != null and beat.once == StoryBeat.OnceScope.SAVE and beat.once_per == &"":
			GameState.set_flag(beat.get_once_flag())
	SceneRouter.goto(&"dungeon", {SceneRouter.KEY_SKIP_TO_GENERATED: true})
	var run_node: DungeonRun = null
	for i: int in 600:
		await get_tree().process_frame
		run_node = SceneRouter.current_scene_node as DungeonRun
		if run_node != null and run_node.get_world() != null and run_node.get_state() == DungeonRun.State.EXPLORING:
			break
	var world: RoomWorld = run_node.get_world()
	run_node.instant = false
	var picked: WorldEnemy = null
	for enemy: WorldEnemy in world.get_enemies():
		enemy.encounter = _encounter()
		if picked == null and world.plan_fight(enemy).is_depth():
			picked = enemy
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
	await get_tree().create_timer(1.5).timeout
	await host.shot(NAME + "_0_start")
	if not SPLIT:
		return
	var engine: CombatEngine = scene.get_engine()
	engine.enemies[0].health = 1
	scene.play_hand_card(_attack_index(engine), 0)
	await get_tree().create_timer(0.3).timeout
	await scene.wait_until_idle()
	await get_tree().create_timer(1.0).timeout
	print("living after split: ", engine.enemies.filter(func(e: Combatant) -> bool: return e.is_alive()).size())
	await host.shot(NAME + "_1_after_split")
	var victim: int = -1
	for i: int in engine.enemies.size():
		if engine.enemies[i].is_alive():
			victim = i
	if victim >= 0 and CombatBot.same_turn(engine, engine.turn):
		engine.enemies[victim].health = 1
		scene.play_hand_card(_attack_index(engine), victim)
		await get_tree().create_timer(0.3).timeout
		await scene.wait_until_idle()
		await get_tree().create_timer(1.0).timeout
		print("living after death: ", engine.enemies.filter(func(e: Combatant) -> bool: return e.is_alive()).size())
		await host.shot(NAME + "_2_after_death")
