extends Node
## Screenshot probe for the places that show a card small or in words (tools/web_shots, runs invisibly in a web build):
## a fight with a chain of every kind in the sequence column (a paid and an unpaid spender), a card in flight, the
## tooltip of a hand card, then the Grimoire's detail panel.
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/cards/card_places_probe.gd <png prefix> 1920x1080 [?touch=1]

## Played in this order: costs that link, kinds that differ.
const PLAYS: Array[String] = ["moonlight_beam", "lullaby", "alarm_clock", "full_moon"]
const REST: Array[String] = ["payback_pillow", "porcupine_dream", "weighted_blanket"]

var host: Node


func run() -> void:
	GameState.start_new_game()
	GameState.set_flag(&"intro_seen")
	var request := CombatRequest.new()
	request.encounter = EncounterData.new()
	request.encounter.enemies = [load("res://data/enemies/giant_toad.tres") as EnemyData] as Array[EnemyData]
	for id: String in PLAYS + REST:
		request.deck.append(load("res://data/cards/%s.tres" % id) as CardData)
	var settings: CombatSettings = (load("res://data/combat/combat_settings.tres") as CombatSettings).duplicate()
	settings.mana_per_turn = 12
	settings.hand_size = 7
	settings.auto_end_turn = false
	SceneRouter.goto(&"combat", {SceneRouter.KEY_COMBAT_REQUEST: request, CombatScene.KEY_SETTINGS: settings,
			CombatScene.KEY_AUTO_RETURN: false})
	var scene: CombatScene = null
	for i: int in 600:
		await get_tree().process_frame
		scene = SceneRouter.current_scene_node as CombatScene
		if scene != null and not scene.is_animating():
			break
	await get_tree().create_timer(1.0).timeout
	for id: String in PLAYS:
		var hand: Array[CardData] = scene.get_engine().hand
		var at: int = -1
		for i: int in hand.size():
			if hand[i].resource_path.ends_with("/%s.tres" % id):
				at = i
		scene.play_hand_card(at)
		if id == "lullaby":
			await get_tree().create_timer(0.35).timeout
			await host.shot("flight")
		while scene.is_animating():
			await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	await host.shot("column")
	var left: Array[Node] = scene.find_children("*", "CardView", true, false)
	(left[0] as CardView).simulate_hover(true)
	await get_tree().create_timer(0.4).timeout
	await host.shot("tooltip")
	InputMode.inspect_card(load("res://data/cards/alarm_clock.tres") as CardData)
	await get_tree().create_timer(0.3).timeout
	await host.shot("inspector")
	(get_tree().root.find_children("*", "CardInspector", true, false)[0] as CardInspector).close()
	SceneRouter.goto(&"grimoire")
	await get_tree().create_timer(1.5).timeout
	SceneRouter.current_scene_node.call(&"select_card", load("res://data/cards/lullaby.tres"))
	await get_tree().create_timer(0.5).timeout
	await host.shot("grimoire")
