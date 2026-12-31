extends "res://tools/rooms/dungeon_scenery_probe.gd"
## Screenshot probe for the final boss's two phases (tools/web_shots): phase one, the stun, the swallow, the eye beside
## the body with an unlit spend card in the sequence and one in the hand, and the fight after the eye's death.
## `?part=line` stops at the witch's line instead (the first swallow of a save).
##   node tools/web_shots/run.mjs <out> tools/combat/two_phase_boss_probe.gd <png prefix> 1920x1080 ["?touch=1"]

var _scene: CombatScene


func run() -> void:
	var line: bool = str(JavaScriptBridge.eval("location.search", true)).contains("part=line")
	var world: RoomWorld = await _open({DungeonRun.KEY_MAP_SEED: RUN_SEED, SceneRouter.KEY_SKIP_TO_LEVEL: 7})
	GameState.set_flag(MoonlightOnboarding.FLAG)
	if line:
		GameState.set_flag(&"obi_swallowed_seen", false)
	var run_node := SceneRouter.current_scene_node as DungeonRun
	var boss: WorldEnemy = _boss_or_first(world)
	world.teleport_witch(boss.global_position + Vector3(-3.0, 0, 1.0))
	world.get_camera().snap()
	await _seconds(0.5)
	world.get_rules().tick(100.0)
	world.trigger_encounter(boss)
	for i: int in 1200:
		await get_tree().process_frame
		_scene = run_node.get_combat_overlay() as CombatScene
		if _scene != null and not _scene.is_animating() and _scene.modulate.a > 0.99:
			break
	if _scene == null:
		print("no fight")
		return
	var engine: CombatEngine = _scene.get_engine()
	engine.witch.max_health = 400
	engine.witch.health = 400
	await _seconds(1.0)
	await host.shot("1_phase_one")
	var body: Combatant = engine.enemies[0]
	EffectContext.new(engine, engine.witch, Targeting.Rule.OPPONENT_FRONT).lose_health(body, body.max_health / 2)
	_scene.play_hand_card(0)
	await _idle()
	await host.shot("2_stunned")
	_scene.end_turn()
	for i: int in 1200:
		await get_tree().process_frame
		if _scene.get_view_state().familiar_swallowed:
			break
	await _seconds(0.45)
	await host.shot("3_swallow")
	if line:
		await _seconds(6.0)
		await host.shot("line")
		return
	await _idle()
	engine.mana = 9
	engine.gain_moonlight(4)
	for i: int in 2:
		engine.hand[i] = load("res://data/cards/moonfall.tres") as CardData
	_scene._state = CombatViewState.from_engine(engine)
	for enemy: Combatant in engine.enemies:
		_scene._state.intents[enemy] = engine.get_intent(enemy)
	for i: int in 2:
		_scene._hand_views[i].bind(i, engine.hand[i])
	engine.take_events()
	_scene._refresh_all()
	_scene._refresh_hand_live()
	_scene.play_hand_card(0)
	await _idle()
	await host.shot("4_eye")
	_scene.end_turn()
	await _idle()
	await host.shot("5_next_turn")
	EffectContext.new(engine, engine.witch, Targeting.Rule.OPPONENT_FRONT).lose_health(engine.enemies[0], 999)
	_scene.play_hand_card(0)
	await _idle()
	await host.shot("6_eye_dead")


func _idle() -> void:
	await get_tree().process_frame
	if _scene.is_animating():
		await _scene.playback_finished
	await _seconds(1.3)
