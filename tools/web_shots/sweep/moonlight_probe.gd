extends Node
## Sweep probe (docs/balance/sweep.md): the Moonlight reserve meter. Chain 0-1-2, a cost-3 spender locks 3, then a
## breaking spender and a breaking card dragged over the sequence (preview), and the meter after the break.
##   node tools/web_shots/run.mjs <out> tools/web_shots/sweep/moonlight_probe.gd <png prefix> 1920x1080 [?touch=1]

var host: Node


func _card(cost: int, effects: Array[CardEffect], rule: int, title: String, kind: int) -> CardData:
	var c := CardData.new()
	c.cost = cost
	c.kind = kind as CardData.Kind
	c.effects = effects
	c.target_rule = rule as Targeting.Rule
	c.display_name = title
	c.school = CardData.School.DREAMS
	return c


func _dmg(n: int) -> DamageEffect:
	var e := DamageEffect.new()
	e.amount = n
	e.target = Targeting.Rule.INHERIT
	return e


func _blk(n: int) -> BlockEffect:
	var e := BlockEffect.new()
	e.amount = n
	e.target = Targeting.Rule.SELF
	return e


func _spend(n: int) -> SpendMoonlightEffect:
	var e := SpendMoonlightEffect.new()
	e.cost = n
	return e


func _paid(e: CardEffect) -> CardEffect:
	e.if_paid = true
	return e


func _idx(scene: CombatScene, title: String) -> int:
	var hand: Array[CardData] = scene.get_engine().hand
	for i: int in hand.size():
		if hand[i].display_name == title:
			return i
	return -1


func _play(scene: CombatScene, title: String) -> void:
	scene.play_hand_card(_idx(scene, title))
	await scene.wait_until_idle()
	await get_tree().create_timer(0.6).timeout


func run() -> void:
	var deck: Array[CardData] = [
		_card(0, [_blk(2)], Targeting.Rule.SELF, "Soft Glow", 1),
		_card(1, [_dmg(3)], Targeting.Rule.OPPONENT_FRONT, "Pillow Tap", 0),
		_card(2, [_dmg(4)], Targeting.Rule.OPPONENT_FRONT, "Pillow Swing", 0),
		_card(3, [_dmg(2), _spend(3), _paid(_dmg(6))], Targeting.Rule.OPPONENT_FRONT, "Moon Hammer", 0),
		_card(1, [_blk(3)], Targeting.Rule.SELF, "Dream Pillow", 1),
		_card(1, [_spend(2), _paid(_blk(6))], Targeting.Rule.SELF, "Moon Veil", 1),
	]
	var foe := EnemyData.new()
	foe.max_health = 99
	foe.display_name = "Stone Husk"
	var husk: EnemyData = load("res://data/enemies/stone_husk.tres") as EnemyData
	if husk != null:
		foe = husk
	var enc := EncounterData.new()
	enc.enemies = [foe] as Array[EnemyData]
	var req := CombatRequest.new()
	req.encounter = enc
	req.deck = deck
	req.health = 40
	req.max_health = 40
	req.rng_seed = 3
	var settings: CombatSettings = (load("res://data/combat/combat_settings.tres") as CombatSettings).duplicate()
	settings.auto_end_turn = false
	settings.hand_size = 6
	settings.mana_per_turn = 10
	SceneRouter.goto(&"combat", {SceneRouter.KEY_COMBAT_REQUEST: req, CombatScene.KEY_INSTANT: false,
			CombatScene.KEY_AUTO_RETURN: false, CombatScene.KEY_SETTINGS: settings})
	var scene: CombatScene = null
	for i: int in 600:
		await get_tree().process_frame
		scene = SceneRouter.current_scene_node as CombatScene
		if scene != null and scene.is_node_ready():
			break
	await get_tree().create_timer(2.0).timeout
	await scene.wait_until_idle()
	for title: String in ["Soft Glow", "Pillow Tap", "Pillow Swing", "Moon Hammer"]:
		await _play(scene, title)
	await get_tree().create_timer(1.0).timeout
	await host.shot("before_break")
	var col: Vector2 = scene.get_zone_center(CombatScene.ZONE_SEQUENCE)
	scene.begin_drag(_idx(scene, "Moon Veil"))
	scene.drag_to(col)
	await get_tree().create_timer(0.8).timeout
	await host.shot("drag_breaking_spender")
	var away: Vector2 = scene.get_hand_views().back().get_card_rect().get_center()
	scene.drag_to(away)
	await get_tree().create_timer(0.3).timeout
	scene.drop_at(away)
	await get_tree().create_timer(0.5).timeout
	scene.begin_drag(_idx(scene, "Dream Pillow"))
	scene.drag_to(col)
	await get_tree().create_timer(0.8).timeout
	await host.shot("drag_breaking_card")
	scene.drop_at(col)
	await scene.wait_until_idle()
	await get_tree().create_timer(1.2).timeout
	await host.shot("after_break")
